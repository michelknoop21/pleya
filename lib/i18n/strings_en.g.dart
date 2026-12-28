///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

part of 'strings.g.dart';

// Path: <root>
typedef TranslationsEn = Translations; // ignore: unused_element
class Translations with BaseTranslations<AppLocale, Translations> {
	/// Returns the current translations of the given [context].
	///
	/// Usage:
	/// final t = Translations.of(context);
	static Translations of(BuildContext context) => InheritedLocaleData.of<AppLocale, Translations>(context).translations;

	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	Translations({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.en,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ) {
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <en>.
	@override final TranslationMetadata<AppLocale, Translations> $meta;

	/// Access flat map
	dynamic operator[](String key) => $meta.getTranslation(key);

	late final Translations _root = this; // ignore: unused_field

	Translations $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => Translations(meta: meta ?? this.$meta);

	// Translations
	late final TranslationsStatesEn states = TranslationsStatesEn.internal(_root);
	late final TranslationsAppEn app = TranslationsAppEn.internal(_root);
	late final TranslationsAuthEn auth = TranslationsAuthEn.internal(_root);
	late final TranslationsCommonEn common = TranslationsCommonEn.internal(_root);
	late final TranslationsScreensEn screens = TranslationsScreensEn.internal(_root);
	late final TranslationsUpdateEn update = TranslationsUpdateEn.internal(_root);
	late final TranslationsSettingsEn settings = TranslationsSettingsEn.internal(_root);
	late final TranslationsSearchEn search = TranslationsSearchEn.internal(_root);
	late final TranslationsHotkeysEn hotkeys = TranslationsHotkeysEn.internal(_root);
	late final TranslationsFileInfoEn fileInfo = TranslationsFileInfoEn.internal(_root);
	late final TranslationsDetailActionsEn detailActions = TranslationsDetailActionsEn.internal(_root);
	late final TranslationsMediaMenuEn mediaMenu = TranslationsMediaMenuEn.internal(_root);
	late final TranslationsRateSheetEn rateSheet = TranslationsRateSheetEn.internal(_root);
	late final TranslationsAccessibilityEn accessibility = TranslationsAccessibilityEn.internal(_root);
	late final TranslationsTooltipsEn tooltips = TranslationsTooltipsEn.internal(_root);
	late final TranslationsVideoControlsEn videoControls = TranslationsVideoControlsEn.internal(_root);
	late final TranslationsUserStatusEn userStatus = TranslationsUserStatusEn.internal(_root);
	late final TranslationsMessagesEn messages = TranslationsMessagesEn.internal(_root);
	late final TranslationsSubtitlingStylingEn subtitlingStyling = TranslationsSubtitlingStylingEn.internal(_root);
	late final TranslationsMpvConfigEn mpvConfig = TranslationsMpvConfigEn.internal(_root);
	late final TranslationsDialogEn dialog = TranslationsDialogEn.internal(_root);
	late final TranslationsProfilesEn profiles = TranslationsProfilesEn.internal(_root);
	late final TranslationsConnectionsEn connections = TranslationsConnectionsEn.internal(_root);
	late final TranslationsDiscoverEn discover = TranslationsDiscoverEn.internal(_root);
	late final TranslationsMobileDetailEn mobileDetail = TranslationsMobileDetailEn.internal(_root);
	late final TranslationsErrorsEn errors = TranslationsErrorsEn.internal(_root);
	late final TranslationsNoticesEn notices = TranslationsNoticesEn.internal(_root);
	late final TranslationsLibrariesEn libraries = TranslationsLibrariesEn.internal(_root);
	late final TranslationsAboutEn about = TranslationsAboutEn.internal(_root);
	late final TranslationsServerSelectionEn serverSelection = TranslationsServerSelectionEn.internal(_root);
	late final TranslationsHubDetailEn hubDetail = TranslationsHubDetailEn.internal(_root);
	late final TranslationsLogsEn logs = TranslationsLogsEn.internal(_root);
	late final TranslationsLicensesEn licenses = TranslationsLicensesEn.internal(_root);
	late final TranslationsNavigationEn navigation = TranslationsNavigationEn.internal(_root);
	late final TranslationsWatchlistEn watchlist = TranslationsWatchlistEn.internal(_root);
	late final TranslationsMyPleyaEn myPleya = TranslationsMyPleyaEn.internal(_root);
	late final TranslationsLiveTvEn liveTv = TranslationsLiveTvEn.internal(_root);
	late final TranslationsCollectionsEn collections = TranslationsCollectionsEn.internal(_root);
	late final TranslationsPlaylistsEn playlists = TranslationsPlaylistsEn.internal(_root);
	late final TranslationsWatchTogetherEn watchTogether = TranslationsWatchTogetherEn.internal(_root);
	late final TranslationsDownloadsEn downloads = TranslationsDownloadsEn.internal(_root);
	late final TranslationsShadersEn shaders = TranslationsShadersEn.internal(_root);
	late final TranslationsCompanionRemoteEn companionRemote = TranslationsCompanionRemoteEn.internal(_root);
	late final TranslationsVideoSettingsEn videoSettings = TranslationsVideoSettingsEn.internal(_root);
	late final TranslationsPerformanceOverlayEn performanceOverlay = TranslationsPerformanceOverlayEn.internal(_root);
	late final TranslationsExternalPlayerEn externalPlayer = TranslationsExternalPlayerEn.internal(_root);
	late final TranslationsMetadataEditEn metadataEdit = TranslationsMetadataEditEn.internal(_root);
	late final TranslationsMatchScreenEn matchScreen = TranslationsMatchScreenEn.internal(_root);
	late final TranslationsServerTasksEn serverTasks = TranslationsServerTasksEn.internal(_root);
	late final TranslationsSeerrEn seerr = TranslationsSeerrEn.internal(_root);
	late final TranslationsTautulliEn tautulli = TranslationsTautulliEn.internal(_root);
	late final TranslationsNowWatchingEn nowWatching = TranslationsNowWatchingEn.internal(_root);
	late final TranslationsTraktEn trakt = TranslationsTraktEn.internal(_root);
	late final TranslationsTrackersEn trackers = TranslationsTrackersEn.internal(_root);
	late final TranslationsAddServerEn addServer = TranslationsAddServerEn.internal(_root);
	late final TranslationsAddLocalFolderEn addLocalFolder = TranslationsAddLocalFolderEn.internal(_root);
	late final TranslationsPleyaShareEn pleyaShare = TranslationsPleyaShareEn.internal(_root);
	late final TranslationsSourcePickerEn sourcePicker = TranslationsSourcePickerEn.internal(_root);
	late final TranslationsUnifiedCatalogEn unifiedCatalog = TranslationsUnifiedCatalogEn.internal(_root);
	late final TranslationsTvNavigationEn tvNavigation = TranslationsTvNavigationEn.internal(_root);
	late final TranslationsTvMyPleyaEn tvMyPleya = TranslationsTvMyPleyaEn.internal(_root);
	late final TranslationsTvAccountMenuEn tvAccountMenu = TranslationsTvAccountMenuEn.internal(_root);
	late final TranslationsTvOfflineHomeEn tvOfflineHome = TranslationsTvOfflineHomeEn.internal(_root);
	late final TranslationsTvContextMenuEn tvContextMenu = TranslationsTvContextMenuEn.internal(_root);
	late final TranslationsLanguageSettingsEn languageSettings = TranslationsLanguageSettingsEn.internal(_root);
	late final TranslationsAssistantEn assistant = TranslationsAssistantEn.internal(_root);
	late final TranslationsPlaybackHandoffEn playbackHandoff = TranslationsPlaybackHandoffEn.internal(_root);
	late final TranslationsFlyFollowEn flyFollow = TranslationsFlyFollowEn.internal(_root);
	late final TranslationsLocalLibraryEn localLibrary = TranslationsLocalLibraryEn.internal(_root);
	late final TranslationsSettingsStudioEn settingsStudio = TranslationsSettingsStudioEn.internal(_root);
	late final TranslationsSeerrIssuesEn seerrIssues = TranslationsSeerrIssuesEn.internal(_root);
	late final TranslationsPleyaNotificationsEn pleyaNotifications = TranslationsPleyaNotificationsEn.internal(_root);
}

// Path: states
class TranslationsStatesEn {
	TranslationsStatesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Nothing here yet'
	String get emptyTitle => 'Nothing here yet';

	/// en: 'Something went wrong'
	String get errorTitle => 'Something went wrong';

	/// en: 'You're offline'
	String get offlineTitle => 'You\'re offline';

	/// en: 'Reconnect to load this content.'
	String get offlineMessage => 'Reconnect to load this content.';
}

// Path: app
class TranslationsAppEn {
	TranslationsAppEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pleya'
	String get title => 'Pleya';
}

// Path: auth
class TranslationsAuthEn {
	TranslationsAuthEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sign in'
	String get signIn => 'Sign in';

	/// en: 'Sign in with Plex'
	String get signInWithPlex => 'Sign in with Plex';

	/// en: 'Show QR Code'
	String get showQRCode => 'Show QR Code';

	/// en: 'Authenticate'
	String get authenticate => 'Authenticate';

	/// en: 'Sign-in wasn't completed. Please try again.'
	String get authenticationTimeout => 'Sign-in wasn\'t completed. Please try again.';

	/// en: 'Scan this QR code to sign in'
	String get scanQRToSignIn => 'Scan this QR code to sign in';

	/// en: 'Or go to ${url} and enter this code:'
	String plexLinkInstructions({required Object url}) => 'Or go to ${url} and enter this code:';

	/// en: 'Getting a code…'
	String get preparingCode => 'Getting a code…';

	/// en: 'Checking your account…'
	String get checkingAccount => 'Checking your account…';

	/// en: 'Signing in…'
	String get signingIn => 'Signing in…';

	/// en: 'Sign in as ${name}?'
	String confirmAccountTitle({required Object name}) => 'Sign in as ${name}?';

	/// en: 'Don't recognize this account? Choose Other account.'
	String get confirmAccountHint => 'Don\'t recognize this account? Choose Other account.';

	/// en: 'Continue'
	String get confirmAccountContinue => 'Continue';

	/// en: 'Other account'
	String get otherAccount => 'Other account';

	/// en: 'Couldn't check which account this is, so you're not signed in. Try again.'
	String get accountCheckFailed => 'Couldn\'t check which account this is, so you\'re not signed in. Try again.';

	/// en: 'Waiting for authentication... Sign in from your browser.'
	String get waitingForAuth => 'Waiting for authentication...\nSign in from your browser.';

	/// en: 'Use browser'
	String get useBrowser => 'Use browser';

	/// en: 'or'
	String get or => 'or';

	/// en: 'Connect to Jellyfin'
	String get connectToJellyfin => 'Connect to Jellyfin';

	/// en: 'Use Quick Connect'
	String get useQuickConnect => 'Use Quick Connect';

	/// en: 'Open Quick Connect in Jellyfin and enter this code.'
	String get quickConnectInstructions => 'Open Quick Connect in Jellyfin and enter this code.';

	/// en: 'Waiting for approval…'
	String get quickConnectWaiting => 'Waiting for approval…';

	/// en: 'Cancel'
	String get quickConnectCancel => 'Cancel';

	/// en: 'Quick Connect expired. Try again.'
	String get quickConnectExpired => 'Quick Connect expired. Try again.';

	/// en: 'Choose how to sign in'
	String get chooseHowToSignIn => 'Choose how to sign in';

	/// en: 'Pleya connects to your Plex or Jellyfin media server. Pick one to get started.'
	String get chooseHowToSignInDescription => 'Pleya connects to your Plex or Jellyfin media server. Pick one to get started.';

	/// en: 'Using a Jellyfin server? Connect to Jellyfin instead'
	String get usingJellyfinInstead => 'Using a Jellyfin server? Connect to Jellyfin instead';

	/// en: 'Try again'
	String get tryAgain => 'Try again';

	/// en: 'Plex auth token'
	String get plexTokenLabel => 'Plex auth token';

	/// en: 'Enter your plex.tv token'
	String get plexTokenHint => 'Enter your plex.tv token';

	/// en: 'Authentication service is not ready yet. Try again in a moment.'
	String get serviceNotReady => 'Authentication service is not ready yet. Try again in a moment.';

	/// en: 'Your media. Your way.'
	String get tagline => 'Your media. Your way.';
}

// Path: common
class TranslationsCommonEn {
	TranslationsCommonEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Cancel'
	String get cancel => 'Cancel';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'Clear'
	String get clear => 'Clear';

	/// en: 'Reset'
	String get reset => 'Reset';

	/// en: 'Later'
	String get later => 'Later';

	/// en: 'Submit'
	String get submit => 'Submit';

	/// en: 'Confirm'
	String get confirm => 'Confirm';

	/// en: 'Retry'
	String get retry => 'Retry';

	/// en: 'Details'
	String get details => 'Details';

	/// en: 'Logout'
	String get logout => 'Logout';

	/// en: 'Unknown'
	String get unknown => 'Unknown';

	/// en: 'Refresh'
	String get refresh => 'Refresh';

	/// en: 'Yes'
	String get yes => 'Yes';

	/// en: 'No'
	String get no => 'No';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Shuffle'
	String get shuffle => 'Shuffle';

	/// en: 'Add to...'
	String get addTo => 'Add to...';

	/// en: 'Create new'
	String get createNew => 'Create new';

	/// en: 'Connect'
	String get connect => 'Connect';

	/// en: 'Disconnect'
	String get disconnect => 'Disconnect';

	/// en: 'Play'
	String get play => 'Play';

	/// en: 'Pause'
	String get pause => 'Pause';

	/// en: 'Resume'
	String get resume => 'Resume';

	/// en: 'Share'
	String get share => 'Share';

	/// en: 'Error'
	String get error => 'Error';

	/// en: 'Search'
	String get search => 'Search';

	/// en: 'Home'
	String get home => 'Home';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Settings'
	String get settings => 'Settings';

	/// en: 'Mute'
	String get mute => 'Mute';

	/// en: 'OK'
	String get ok => 'OK';

	/// en: 'Off'
	String get off => 'Off';

	/// en: 'On'
	String get on => 'On';

	/// en: 'Season ${number}'
	String seasonNumber({required Object number}) => 'Season ${number}';

	/// en: 'Episode ${number} - ${title}'
	String episodeNumberTitle({required Object number, required Object title}) => 'Episode ${number} - ${title}';

	/// en: 'Chapter ${number}'
	String chapterNumber({required Object number}) => 'Chapter ${number}';

	/// en: 'Reconnect'
	String get reconnect => 'Reconnect';

	/// en: 'Exit'
	String get exit => 'Exit';

	/// en: 'View All'
	String get viewAll => 'View All';

	/// en: 'Checking network...'
	String get checkingNetwork => 'Checking network...';

	/// en: 'Refreshing servers...'
	String get refreshingServers => 'Refreshing servers...';

	/// en: 'Loading servers...'
	String get loadingServers => 'Loading servers...';

	/// en: 'Connecting to servers...'
	String get connectingToServers => 'Connecting to servers...';

	/// en: 'Starting offline mode...'
	String get startingOfflineMode => 'Starting offline mode...';

	/// en: 'Loading...'
	String get loading => 'Loading...';

	/// en: 'Fullscreen'
	String get fullscreen => 'Fullscreen';

	/// en: 'Exit fullscreen'
	String get exitFullscreen => 'Exit fullscreen';

	/// en: 'Press back again to exit'
	String get pressBackAgainToExit => 'Press back again to exit';

	/// en: 'Decrease $label'
	String decreaseValue({required Object label}) => 'Decrease ${label}';

	/// en: 'Increase $label'
	String increaseValue({required Object label}) => 'Increase ${label}';

	/// en: 'This took too long. Please try again.'
	String get timedOut => 'This took too long. Please try again.';

	/// en: 'Online'
	String get online => 'Online';

	/// en: 'Offline'
	String get offline => 'Offline';
}

// Path: screens
class TranslationsScreensEn {
	TranslationsScreensEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Licenses'
	String get licenses => 'Licenses';

	/// en: 'Switch Profile'
	String get switchProfile => 'Switch Profile';

	/// en: 'Who's watching?'
	String get whoIsWatching => 'Who\'s watching?';

	/// en: 'Who's watching?'
	String get whoIsWatchingPhone => 'Who\'s watching?';

	/// en: 'Manage profiles'
	String get manageProfiles => 'Manage profiles';

	/// en: 'Subtitle Styling'
	String get subtitleStyling => 'Subtitle Styling';

	/// en: 'mpv.conf'
	String get mpvConfig => 'mpv.conf';

	/// en: 'Logs'
	String get logs => 'Logs';
}

// Path: update
class TranslationsUpdateEn {
	TranslationsUpdateEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Update Available'
	String get available => 'Update Available';

	/// en: 'Version ${version} is available'
	String versionAvailable({required Object version}) => 'Version ${version} is available';

	/// en: 'Current: ${version}'
	String currentVersion({required Object version}) => 'Current: ${version}';

	/// en: 'Skip This Version'
	String get skipVersion => 'Skip This Version';

	/// en: 'View Release'
	String get viewRelease => 'View Release';

	/// en: 'You are on the latest version'
	String get latestVersion => 'You are on the latest version';

	/// en: 'Failed to check for updates'
	String get checkFailed => 'Failed to check for updates';

	/// en: 'Go to ${address} in a browser and install the new version over this one.'
	String downloadHint({required Object address}) => 'Go to ${address} in a browser and install the new version over this one.';

	/// en: 'Open Download Page'
	String get openDownloadPage => 'Open Download Page';

	/// en: 'Could not open the page. Go to ${address} in a browser yourself.'
	String openDownloadPageFailed({required Object address}) => 'Could not open the page. Go to ${address} in a browser yourself.';
}

// Path: settings
class TranslationsSettingsEn {
	TranslationsSettingsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Privacy'
	String get privacy => 'Privacy';

	/// en: 'Show discussions from Trakt'
	String get showTraktDiscussions => 'Show discussions from Trakt';

	/// en: 'Share my activity'
	String get shareActivity => 'Share my activity';

	/// en: 'Others in the household see what you watched'
	String get shareActivityDescription => 'Others in the household see what you watched';

	/// en: 'Share my activity on ${server}'
	String shareActivityServer({required Object server}) => 'Share my activity on ${server}';

	/// en: 'Could not save this. Nothing changed.'
	String get shareActivitySaveFailed => 'Could not save this. Nothing changed.';

	/// en: 'Could not read this setting. Press to try again.'
	String get shareActivityUnreadable => 'Could not read this setting. Press to try again.';

	/// en: 'Search settings'
	String get searchHint => 'Search settings';

	/// en: 'URL'
	String get urlLabel => 'URL';

	/// en: 'Settings'
	String get title => 'Settings';

	/// en: 'Support Pleya'
	String get supportDeveloper => 'Support Pleya';

	/// en: 'Donate via Liberapay to fund development'
	String get supportDeveloperDescription => 'Donate via Liberapay to fund development';

	/// en: 'Language'
	String get language => 'Language';

	/// en: 'Theme'
	String get theme => 'Theme';

	/// en: 'Appearance'
	String get appearance => 'Appearance';

	/// en: 'Video Playback'
	String get videoPlayback => 'Video Playback';

	/// en: 'Configure playback behavior'
	String get videoPlaybackDescription => 'Configure playback behavior';

	/// en: 'Advanced'
	String get advanced => 'Advanced';

	/// en: 'Episode Poster Style'
	String get episodePosterMode => 'Episode Poster Style';

	/// en: 'Series Poster'
	String get seriesPoster => 'Series Poster';

	/// en: 'Season Poster'
	String get seasonPoster => 'Season Poster';

	/// en: 'Thumbnail'
	String get episodeThumbnail => 'Thumbnail';

	/// en: 'Display featured content carousel on home screen'
	String get showHeroSectionDescription => 'Display featured content carousel on home screen';

	/// en: 'Seconds'
	String get secondsLabel => 'Seconds';

	/// en: 'Minutes'
	String get minutesLabel => 'Minutes';

	/// en: 's'
	String get secondsShort => 's';

	/// en: 'm'
	String get minutesShort => 'm';

	/// en: 'Enter duration (${min}-${max})'
	String durationHint({required Object min, required Object max}) => 'Enter duration (${min}-${max})';

	/// en: 'System'
	String get systemTheme => 'System';

	/// en: 'Light'
	String get lightTheme => 'Light';

	/// en: 'Dark'
	String get darkTheme => 'Dark';

	/// en: 'OLED'
	String get oledTheme => 'OLED';

	/// en: 'Library Density'
	String get libraryDensity => 'Library Density';

	/// en: 'Compact'
	String get compact => 'Compact';

	/// en: 'Comfortable'
	String get comfortable => 'Comfortable';

	/// en: 'View Mode'
	String get viewMode => 'View Mode';

	/// en: 'Grid'
	String get gridView => 'Grid';

	/// en: 'List'
	String get listView => 'List';

	/// en: 'Show Hero Section'
	String get showHeroSection => 'Show Hero Section';

	/// en: 'Hover-expand cards'
	String get hoverExpandCards => 'Hover-expand cards';

	/// en: 'Grow a preview card with quick actions when hovering a poster'
	String get hoverExpandCardsDescription => 'Grow a preview card with quick actions when hovering a poster';

	/// en: 'Continue Watching Action'
	String get continueWatchingAction => 'Continue Watching Action';

	/// en: 'Play'
	String get continueWatchingPlay => 'Play';

	/// en: 'Open Details'
	String get continueWatchingDetails => 'Open Details';

	/// en: 'Episode Action'
	String get episodeAction => 'Episode Action';

	/// en: 'Play'
	String get episodePlay => 'Play';

	/// en: 'Open Details'
	String get episodeDetails => 'Open Details';

	/// en: 'Use Home Layout'
	String get useGlobalHubs => 'Use Home Layout';

	/// en: 'Show unified home hubs. Otherwise use library recommendations.'
	String get useGlobalHubsDescription => 'Show unified home hubs. Otherwise use library recommendations.';

	/// en: 'Show Server Name on Hubs'
	String get showServerNameOnHubs => 'Show Server Name on Hubs';

	/// en: 'Always show server names in hub titles.'
	String get showServerNameOnHubsDescription => 'Always show server names in hub titles.';

	/// en: 'Group Libraries by Server'
	String get groupLibrariesByServer => 'Group Libraries by Server';

	/// en: 'Group sidebar libraries under each media server.'
	String get groupLibrariesByServerDescription => 'Group sidebar libraries under each media server.';

	/// en: 'Always Keep Sidebar Open'
	String get alwaysKeepSidebarOpen => 'Always Keep Sidebar Open';

	/// en: 'Sidebar stays expanded and content area adjusts to fit'
	String get alwaysKeepSidebarOpenDescription => 'Sidebar stays expanded and content area adjusts to fit';

	/// en: 'Show Unwatched Count'
	String get showUnwatchedCount => 'Show Unwatched Count';

	/// en: 'Display unwatched episode count on shows and seasons'
	String get showUnwatchedCountDescription => 'Display unwatched episode count on shows and seasons';

	/// en: 'Show Episode Number on Cards'
	String get showEpisodeNumberOnCards => 'Show Episode Number on Cards';

	/// en: 'Show season and episode number on episode cards'
	String get showEpisodeNumberOnCardsDescription => 'Show season and episode number on episode cards';

	/// en: 'Show Season Posters on Tabs'
	String get showSeasonPostersOnTabs => 'Show Season Posters on Tabs';

	/// en: 'Show each season's poster above its tab'
	String get showSeasonPostersOnTabsDescription => 'Show each season\'s poster above its tab';

	/// en: 'Liquid Glass'
	String get liquidGlass => 'Liquid Glass';

	/// en: 'Glass surfaces on the tab bar, player and buttons.'
	String get liquidGlassDescription => 'Glass surfaces on the tab bar, player and buttons.';

	/// en: 'Full TV Cards'
	String get tvFullCardLayout => 'Full TV Cards';

	/// en: 'Use image-only TV cards with actor names overlaid'
	String get tvFullCardLayoutDescription => 'Use image-only TV cards with actor names overlaid';

	/// en: 'Focus Glow'
	String get focusGlow => 'Focus Glow';

	/// en: 'Draw a soft glow around the focused card'
	String get focusGlowDescription => 'Draw a soft glow around the focused card';

	/// en: 'Show Titles Under Posters'
	String get tvShowTitlesUnderPosters => 'Show Titles Under Posters';

	/// en: 'Print the title under each poster in the catalog'
	String get tvShowTitlesUnderPostersDescription => 'Print the title under each poster in the catalog';

	/// en: 'Reduce Motion'
	String get tvReduceMotion => 'Reduce Motion';

	/// en: 'Use instant cuts instead of crossfades and slides throughout the app'
	String get tvReduceMotionDescription => 'Use instant cuts instead of crossfades and slides throughout the app';

	/// en: 'Show Logo on Featured Banner'
	String get tvHeroClearLogo => 'Show Logo on Featured Banner';

	/// en: 'Show a title's logo on the home banner instead of its printed title'
	String get tvHeroClearLogoDescription => 'Show a title\'s logo on the home banner instead of its printed title';

	/// en: 'Rotate Featured Banner Automatically'
	String get tvHeroAutoAdvance => 'Rotate Featured Banner Automatically';

	/// en: 'Cycle through featured titles on their own after a few seconds'
	String get tvHeroAutoAdvanceDescription => 'Cycle through featured titles on their own after a few seconds';

	/// en: 'Visual Effects'
	String get visualEffects => 'Visual Effects';

	/// en: 'Auto'
	String get visualEffectsAuto => 'Auto';

	/// en: 'Reduce effects automatically on low-power devices'
	String get visualEffectsAutoDescription => 'Reduce effects automatically on low-power devices';

	/// en: 'Full'
	String get visualEffectsFull => 'Full';

	/// en: 'Reduced'
	String get visualEffectsReduced => 'Reduced';

	/// en: 'Fewer animations and lower-resolution artwork'
	String get visualEffectsReducedDescription => 'Fewer animations and lower-resolution artwork';

	/// en: 'Hide Spoilers for Unwatched Episodes'
	String get hideSpoilers => 'Hide Spoilers for Unwatched Episodes';

	/// en: 'Blur thumbnails and descriptions for unwatched episodes'
	String get hideSpoilersDescription => 'Blur thumbnails and descriptions for unwatched episodes';

	/// en: 'Player Backend'
	String get playerBackend => 'Player Backend';

	/// en: 'ExoPlayer (Recommended)'
	String get exoPlayer => 'ExoPlayer (Recommended)';

	/// en: 'mpv'
	String get mpv => 'mpv';

	/// en: 'Hardware Decoding'
	String get hardwareDecoding => 'Hardware Decoding';

	/// en: 'Use hardware acceleration when available'
	String get hardwareDecodingDescription => 'Use hardware acceleration when available';

	/// en: 'Buffer Size'
	String get bufferSize => 'Buffer Size';

	/// en: '${size}MB'
	String bufferSizeMB({required Object size}) => '${size}MB';

	/// en: 'Auto (Recommended)'
	String get bufferSizeAuto => 'Auto (Recommended)';

	/// en: '${heap}MB memory available. A ${size}MB buffer may affect playback.'
	String bufferSizeWarning({required Object heap, required Object size}) => '${heap}MB memory available. A ${size}MB buffer may affect playback.';

	/// en: 'Default Quality'
	String get defaultQualityTitle => 'Default Quality';

	/// en: 'Used when starting playback. Lower values reduce bandwidth.'
	String get defaultQualityDescription => 'Used when starting playback. Lower values reduce bandwidth.';

	/// en: 'Maximum Resolution'
	String get displayMaxResolutionTitle => 'Maximum Resolution';

	/// en: 'Caps what this device asks a server for, even when the file is larger.'
	String get displayMaxResolutionDescription => 'Caps what this device asks a server for, even when the file is larger.';

	/// en: 'detected: ${resolution}'
	String displayMaxResolutionNow({required Object resolution}) => 'detected: ${resolution}';

	late final TranslationsSettingsDisplayMaxResolutionOptionsEn displayMaxResolutionOptions = TranslationsSettingsDisplayMaxResolutionOptionsEn.internal(_root);
	late final TranslationsSettingsDisplayMaxResolutionOptionDescriptionsEn displayMaxResolutionOptionDescriptions = TranslationsSettingsDisplayMaxResolutionOptionDescriptionsEn.internal(_root);

	/// en: 'Subtitle Styling'
	String get subtitleStyling => 'Subtitle Styling';

	/// en: 'Customize subtitle appearance'
	String get subtitleStylingDescription => 'Customize subtitle appearance';

	/// en: 'Small Skip Duration'
	String get smallSkipDuration => 'Small Skip Duration';

	/// en: 'Large Skip Duration'
	String get largeSkipDuration => 'Large Skip Duration';

	/// en: 'Rewind on Resume'
	String get rewindOnResume => 'Rewind on Resume';

	/// en: '${seconds} seconds'
	String secondsUnit({required Object seconds}) => '${seconds} seconds';

	/// en: 'Default Sleep Timer'
	String get defaultSleepTimer => 'Default Sleep Timer';

	/// en: '${minutes} minutes'
	String minutesUnit({required Object minutes}) => '${minutes} minutes';

	/// en: 'Remember track selections per show/movie'
	String get rememberTrackSelections => 'Remember track selections per show/movie';

	/// en: 'Start the next episode in the audio and subtitle language you last picked by hand. Syncs to your other Apple devices via iCloud.'
	String get rememberTrackSelectionsDescription => 'Start the next episode in the audio and subtitle language you last picked by hand. Syncs to your other Apple devices via iCloud.';

	/// en: 'Also save the language to Plex'
	String get writeSeriesLanguageToServer => 'Also save the language to Plex';

	/// en: 'Writes the language onto the show in Plex, so Android, Windows and the official Plex apps follow it too. Overwrites what you set by hand there.'
	String get writeSeriesLanguageToServerDescription => 'Writes the language onto the show in Plex, so Android, Windows and the official Plex apps follow it too. Overwrites what you set by hand there.';

	/// en: 'Show chapter markers on seek bar'
	String get showChapterMarkersOnTimeline => 'Show chapter markers on seek bar';

	/// en: 'Segment the seek bar at chapter boundaries'
	String get showChapterMarkersOnTimelineDescription => 'Segment the seek bar at chapter boundaries';

	/// en: 'Click on video to toggle play/pause'
	String get clickVideoTogglesPlayback => 'Click on video to toggle play/pause';

	/// en: 'Click video to play/pause instead of showing controls.'
	String get clickVideoTogglesPlaybackDescription => 'Click video to play/pause instead of showing controls.';

	/// en: 'Video Player Controls'
	String get videoPlayerControls => 'Video Player Controls';

	/// en: 'Keyboard Shortcuts'
	String get keyboardShortcuts => 'Keyboard Shortcuts';

	/// en: 'Customize keyboard shortcuts'
	String get keyboardShortcutsDescription => 'Customize keyboard shortcuts';

	/// en: 'Video Player Navigation'
	String get videoPlayerNavigation => 'Video Player Navigation';

	/// en: 'Use arrow keys to navigate video player controls'
	String get videoPlayerNavigationDescription => 'Use arrow keys to navigate video player controls';

	/// en: 'Watch Together Relay'
	String get watchTogetherRelay => 'Watch Together Relay';

	/// en: 'Set a custom relay. Everyone must use the same server.'
	String get watchTogetherRelayDescription => 'Set a custom relay. Everyone must use the same server.';

	/// en: 'https://my-relay.example.com'
	String get watchTogetherRelayHint => 'https://my-relay.example.com';

	/// en: 'Crash Reporting'
	String get crashReporting => 'Crash Reporting';

	/// en: 'Send crash reports to help improve the app'
	String get crashReportingDescription => 'Send crash reports to help improve the app';

	/// en: 'Debug Logging'
	String get debugLogging => 'Debug Logging';

	/// en: 'Enable detailed logging for troubleshooting'
	String get debugLoggingDescription => 'Enable detailed logging for troubleshooting';

	/// en: 'View Logs'
	String get viewLogs => 'View Logs';

	/// en: 'View application logs'
	String get viewLogsDescription => 'View application logs';

	/// en: 'Clear Cache'
	String get clearCache => 'Clear Cache';

	/// en: 'Clear cached images and data. Content may load slower.'
	String get clearCacheDescription => 'Clear cached images and data. Content may load slower.';

	/// en: 'Cache cleared successfully'
	String get clearCacheSuccess => 'Cache cleared successfully';

	/// en: 'Reset Settings'
	String get resetSettings => 'Reset Settings';

	/// en: 'Restore default settings. This can't be undone.'
	String get resetSettingsDescription => 'Restore default settings. This can\'t be undone.';

	/// en: 'Settings reset successfully'
	String get resetSettingsSuccess => 'Settings reset successfully';

	/// en: 'Backup'
	String get backup => 'Backup';

	/// en: 'Export Settings'
	String get exportSettings => 'Export Settings';

	/// en: 'Save your preferences to a file'
	String get exportSettingsDescription => 'Save your preferences to a file';

	/// en: 'Settings exported'
	String get exportSettingsSuccess => 'Settings exported';

	/// en: 'Could not export settings'
	String get exportSettingsFailed => 'Could not export settings';

	/// en: 'Import Settings'
	String get importSettings => 'Import Settings';

	/// en: 'Restore preferences from a file'
	String get importSettingsDescription => 'Restore preferences from a file';

	/// en: 'This will replace your current settings. Continue?'
	String get importSettingsConfirm => 'This will replace your current settings. Continue?';

	/// en: 'Settings imported'
	String get importSettingsSuccess => 'Settings imported';

	/// en: 'Could not import settings'
	String get importSettingsFailed => 'Could not import settings';

	/// en: 'This file isn't a valid Pleya settings export'
	String get importSettingsInvalidFile => 'This file isn\'t a valid Pleya settings export';

	/// en: 'Sign in before importing settings'
	String get importSettingsNoUser => 'Sign in before importing settings';

	/// en: 'Sync Settings via iCloud'
	String get icloudSync => 'Sync Settings via iCloud';

	/// en: 'Keep your preferences in sync across your Apple devices'
	String get icloudSyncDescription => 'Keep your preferences in sync across your Apple devices';

	/// en: 'Sign in to iCloud on this device to sync settings'
	String get icloudSyncUnavailable => 'Sign in to iCloud on this device to sync settings';

	/// en: 'Could not turn on iCloud settings sync'
	String get icloudSyncEnableFailed => 'Could not turn on iCloud settings sync';

	/// en: 'Another Apple device is still on an older Pleya version, so settings are not being shared with it. Update Pleya everywhere to sync again.'
	String get icloudSyncLegacyPeer => 'Another Apple device is still on an older Pleya version, so settings are not being shared with it. Update Pleya everywhere to sync again.';

	/// en: 'Syncing…'
	String get icloudSyncStatusSyncing => 'Syncing…';

	/// en: 'Last sent to iCloud at ${time}'
	String icloudSyncStatusLastSent({required Object time}) => 'Last sent to iCloud at ${time}';

	/// en: 'Could not reach iCloud. Your settings are saved on this device.'
	String get icloudSyncStatusError => 'Could not reach iCloud. Your settings are saved on this device.';

	/// en: 'iCloud has no room left for settings, so not everything is being sent.'
	String get icloudSyncStatusQuota => 'iCloud has no room left for settings, so not everything is being sent.';

	/// en: 'Some settings are too large to send and stay on this device.'
	String get icloudSyncStatusOversize => 'Some settings are too large to send and stay on this device.';

	/// en: 'Shortcuts reset to defaults'
	String get shortcutsReset => 'Shortcuts reset to defaults';

	/// en: 'About'
	String get about => 'About';

	/// en: 'App information and licenses'
	String get aboutDescription => 'App information and licenses';

	/// en: 'Updates'
	String get updates => 'Updates';

	/// en: 'Update Available'
	String get updateAvailable => 'Update Available';

	/// en: 'Check for Updates'
	String get checkForUpdates => 'Check for Updates';

	/// en: 'Automatically check for updates on startup'
	String get autoCheckUpdatesOnStartup => 'Automatically check for updates on startup';

	/// en: 'Notify when an update is available at launch'
	String get autoCheckUpdatesOnStartupDescription => 'Notify when an update is available at launch';

	/// en: 'Please enter a valid number'
	String get validationErrorEnterNumber => 'Please enter a valid number';

	/// en: 'Duration must be between ${min} and ${max} ${unit}'
	String validationErrorDuration({required Object min, required Object max, required Object unit}) => 'Duration must be between ${min} and ${max} ${unit}';

	/// en: 'Shortcut already assigned to ${action}'
	String shortcutAlreadyAssigned({required Object action}) => 'Shortcut already assigned to ${action}';

	/// en: 'Shortcut updated for ${action}'
	String shortcutUpdated({required Object action}) => 'Shortcut updated for ${action}';

	/// en: 'Auto Skip'
	String get autoSkip => 'Auto Skip';

	/// en: 'Auto Skip Intro'
	String get autoSkipIntro => 'Auto Skip Intro';

	/// en: 'Automatically skip intro markers in episodes after a few seconds'
	String get autoSkipIntroDescription => 'Automatically skip intro markers in episodes after a few seconds';

	/// en: 'Auto Skip Credits'
	String get autoSkipCredits => 'Auto Skip Credits';

	/// en: 'Automatically skip credits and play next episode'
	String get autoSkipCreditsDescription => 'Automatically skip credits and play next episode';

	/// en: 'Force Fallback Markers'
	String get forceSkipMarkerFallback => 'Force Fallback Markers';

	/// en: 'Use chapter title patterns even when Plex has markers'
	String get forceSkipMarkerFallbackDescription => 'Use chapter title patterns even when Plex has markers';

	/// en: 'Auto Skip Delay'
	String get autoSkipDelay => 'Auto Skip Delay';

	/// en: 'Wait ${seconds} seconds before auto-skipping'
	String autoSkipDelayDescription({required Object seconds}) => 'Wait ${seconds} seconds before auto-skipping';

	/// en: 'Intro Marker Pattern'
	String get introPattern => 'Intro Marker Pattern';

	/// en: 'Regex pattern to match intro markers in chapter titles'
	String get introPatternDescription => 'Regex pattern to match intro markers in chapter titles';

	/// en: 'Credits Marker Pattern'
	String get creditsPattern => 'Credits Marker Pattern';

	/// en: 'Regex pattern to match credits markers in chapter titles'
	String get creditsPatternDescription => 'Regex pattern to match credits markers in chapter titles';

	/// en: 'Invalid regular expression'
	String get invalidRegex => 'Invalid regular expression';

	/// en: 'Downloads'
	String get downloads => 'Downloads';

	/// en: 'Storage location, WiFi-only, auto-remove'
	String get downloadsDescription => 'Storage location, WiFi-only, auto-remove';

	/// en: 'Choose where to store downloaded content'
	String get downloadLocationDescription => 'Choose where to store downloaded content';

	/// en: 'Default (App Storage)'
	String get downloadLocationDefault => 'Default (App Storage)';

	/// en: 'Custom Location'
	String get downloadLocationCustom => 'Custom Location';

	/// en: 'Select Folder'
	String get selectFolder => 'Select Folder';

	/// en: 'Reset to Default'
	String get resetToDefault => 'Reset to Default';

	/// en: 'Current: ${path}'
	String currentPath({required Object path}) => 'Current: ${path}';

	/// en: 'Download location changed'
	String get downloadLocationChanged => 'Download location changed';

	/// en: 'Download location reset to default'
	String get downloadLocationReset => 'Download location reset to default';

	/// en: 'Selected folder is not writable'
	String get downloadLocationInvalid => 'Selected folder is not writable';

	/// en: 'Failed to select folder'
	String get downloadLocationSelectError => 'Failed to select folder';

	/// en: 'Download on WiFi only'
	String get downloadOnWifiOnly => 'Download on WiFi only';

	/// en: 'Prevent downloads when on cellular data'
	String get downloadOnWifiOnlyDescription => 'Prevent downloads when on cellular data';

	/// en: 'Auto-remove watched downloads'
	String get autoRemoveWatchedDownloads => 'Auto-remove watched downloads';

	/// en: 'Delete watched downloads automatically'
	String get autoRemoveWatchedDownloadsDescription => 'Delete watched downloads automatically';

	/// en: 'Downloads are blocked on cellular. Use WiFi or change the setting.'
	String get cellularDownloadBlocked => 'Downloads are blocked on cellular. Use WiFi or change the setting.';

	/// en: 'Maximum Volume'
	String get maxVolume => 'Maximum Volume';

	/// en: 'Allow volume boost above 100% for quiet media'
	String get maxVolumeDescription => 'Allow volume boost above 100% for quiet media';

	/// en: '${percent}%'
	String maxVolumePercent({required Object percent}) => '${percent}%';

	/// en: 'Discord Rich Presence'
	String get discordRichPresence => 'Discord Rich Presence';

	/// en: 'Show what you're watching on Discord'
	String get discordRichPresenceDescription => 'Show what you\'re watching on Discord';

	/// en: 'Trakt'
	String get trakt => 'Trakt';

	/// en: 'Sync watch history with Trakt'
	String get traktDescription => 'Sync watch history with Trakt';

	/// en: 'Trackers'
	String get trackers => 'Trackers';

	/// en: 'Sync progress to Trakt, MyAnimeList, AniList, and Simkl'
	String get trackersDescription => 'Sync progress to Trakt, MyAnimeList, AniList, and Simkl';

	/// en: 'Requests'
	String get requests => 'Requests';

	/// en: 'Request movies and shows via Jellyseerr or Overseerr'
	String get requestsDescription => 'Request movies and shows via Jellyseerr or Overseerr';

	/// en: 'Library Visibility'
	String get libraryVisibility => 'Library Visibility';

	/// en: 'Choose which libraries appear in the menu'
	String get libraryVisibilityDescription => 'Choose which libraries appear in the menu';

	/// en: 'Home Layout'
	String get homeLayout => 'Home Layout';

	/// en: 'Reorder or hide the rows on the home screen'
	String get homeLayoutDescription => 'Reorder or hide the rows on the home screen';

	/// en: 'Open the home screen once so the rows can be loaded'
	String get homeLayoutEmpty => 'Open the home screen once so the rows can be loaded';

	/// en: 'Move up'
	String get homeLayoutMoveUp => 'Move up';

	/// en: 'Move down'
	String get homeLayoutMoveDown => 'Move down';

	/// en: 'Companion Remote Server'
	String get companionRemoteServer => 'Companion Remote Server';

	/// en: 'Allow mobile devices on your network to control this app'
	String get companionRemoteServerDescription => 'Allow mobile devices on your network to control this app';

	/// en: 'Receive Pleya Fly'
	String get pleyaFlyReceive => 'Receive Pleya Fly';

	/// en: 'An Apple TV can hand its playback to this device. Pleya has to be open.'
	String get pleyaFlyReceiveDescription => 'An Apple TV can hand its playback to this device. Pleya has to be open.';

	/// en: 'Auto Picture-in-Picture'
	String get autoPip => 'Auto Picture-in-Picture';

	/// en: 'Enter picture-in-picture when leaving during playback'
	String get autoPipDescription => 'Enter picture-in-picture when leaving during playback';

	/// en: 'Match Content Frame Rate'
	String get matchContentFrameRate => 'Match Content Frame Rate';

	/// en: 'Match display refresh rate to video content'
	String get matchContentFrameRateDescription => 'Match display refresh rate to video content';

	/// en: 'Match Refresh Rate'
	String get matchRefreshRate => 'Match Refresh Rate';

	/// en: 'Match display refresh rate in fullscreen'
	String get matchRefreshRateDescription => 'Match display refresh rate in fullscreen';

	/// en: 'Match Dynamic Range'
	String get matchDynamicRange => 'Match Dynamic Range';

	/// en: 'Switch HDR on for HDR content, then back to SDR'
	String get matchDynamicRangeDescription => 'Switch HDR on for HDR content, then back to SDR';

	/// en: 'Display Switch Delay'
	String get displaySwitchDelay => 'Display Switch Delay';

	/// en: 'Tunneled Playback'
	String get tunneledPlayback => 'Tunneled Playback';

	/// en: 'Use video tunneling. Disable if HDR playback shows black video.'
	String get tunneledPlaybackDescription => 'Use video tunneling. Disable if HDR playback shows black video.';

	/// en: 'Dolby Vision Conversion'
	String get dvConversionMode => 'Dolby Vision Conversion';

	/// en: 'Choose how ExoPlayer handles Dolby Vision Profile 7 files.'
	String get dvConversionModeDescription => 'Choose how ExoPlayer handles Dolby Vision Profile 7 files.';

	/// en: 'Auto'
	String get dvConversionAuto => 'Auto';

	/// en: 'Native / Disabled'
	String get dvConversionNative => 'Native / Disabled';

	/// en: 'P7 → P8.1'
	String get dvConversionDv81 => 'P7 → P8.1';

	/// en: 'P7 → HEVC'
	String get dvConversionHevcStrip => 'P7 → HEVC';

	/// en: 'Use device capability detection and normal fallback behavior'
	String get dvConversionAutoDescription => 'Use device capability detection and normal fallback behavior';

	/// en: 'Force native DV7 and suppress DV conversion retry'
	String get dvConversionNativeDescription => 'Force native DV7 and suppress DV conversion retry';

	/// en: 'Force inline RPU conversion to Dolby Vision profile 8.1'
	String get dvConversionDv81Description => 'Force inline RPU conversion to Dolby Vision profile 8.1';

	/// en: 'Strip Dolby Vision RPU/EL layers and present plain HEVC'
	String get dvConversionHevcStripDescription => 'Strip Dolby Vision RPU/EL layers and present plain HEVC';

	/// en: 'Ask for profile on app open'
	String get requireProfileSelectionOnOpen => 'Ask for profile on app open';

	/// en: 'Show profile selection every time the app is opened'
	String get requireProfileSelectionOnOpenDescription => 'Show profile selection every time the app is opened';

	/// en: 'Force TV mode'
	String get forceTvMode => 'Force TV mode';

	/// en: 'Force TV layout. For devices that don't auto-detect. Requires restart.'
	String get forceTvModeDescription => 'Force TV layout. For devices that don\'t auto-detect. Requires restart.';

	/// en: 'Start in fullscreen'
	String get startInFullscreen => 'Start in fullscreen';

	/// en: 'Open Pleya in fullscreen mode at launch'
	String get startInFullscreenDescription => 'Open Pleya in fullscreen mode at launch';

	/// en: 'Exit fullscreen on player close'
	String get exitFullscreenOnPlayerClose => 'Exit fullscreen on player close';

	/// en: 'Automatically exit fullscreen when closing the video player'
	String get exitFullscreenOnPlayerCloseDescription => 'Automatically exit fullscreen when closing the video player';

	/// en: 'Auto-Hide Performance Overlay'
	String get autoHidePerformanceOverlay => 'Auto-Hide Performance Overlay';

	/// en: 'Fade the performance overlay with the playback controls'
	String get autoHidePerformanceOverlayDescription => 'Fade the performance overlay with the playback controls';

	/// en: 'Show Navigation Bar Labels'
	String get showNavBarLabels => 'Show Navigation Bar Labels';

	/// en: 'Display text labels under navigation bar icons'
	String get showNavBarLabelsDescription => 'Display text labels under navigation bar icons';

	/// en: 'Startup Section'
	String get startupSection => 'Startup Section';

	/// en: 'Choose which section Pleya opens to when it starts'
	String get startupSectionDescription => 'Choose which section Pleya opens to when it starts';

	/// en: 'Default to Favorite Channels'
	String get liveTvDefaultFavorites => 'Default to Favorite Channels';

	/// en: 'Show only favorite channels when opening Live TV'
	String get liveTvDefaultFavoritesDescription => 'Show only favorite channels when opening Live TV';

	/// en: 'Display'
	String get display => 'Display';

	/// en: 'Home Screen'
	String get homeScreen => 'Home Screen';

	/// en: 'Navigation'
	String get navigation => 'Navigation';

	/// en: 'Window'
	String get window => 'Window';

	/// en: 'Content'
	String get content => 'Content';

	/// en: 'Player'
	String get player => 'Player';

	/// en: 'Seek & Timing'
	String get seekAndTiming => 'Seek & Timing';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'Shift audio relative to video for every title'
	String get audioSyncOffsetDescription => 'Shift audio relative to video for every title';

	/// en: 'Behavior'
	String get behavior => 'Behavior';

	/// en: 'Personalized recommendations'
	String get personalizedRecommendations => 'Personalized recommendations';

	/// en: 'Learn your taste on this device to suggest Top Picks and more. Nothing leaves your device.'
	String get personalizedRecommendationsDescription => 'Learn your taste on this device to suggest Top Picks and more. Nothing leaves your device.';

	/// en: 'App & playback'
	String get sectionLibrary => 'App & playback';

	/// en: 'Integrations'
	String get sectionIntegrations => 'Integrations';
}

// Path: search
class TranslationsSearchEn {
	TranslationsSearchEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search movies, shows, music...'
	String get hint => 'Search movies, shows, music...';

	/// en: 'Try a different search term'
	String get tryDifferentTerm => 'Try a different search term';

	/// en: 'Search your media'
	String get searchYourMedia => 'Search your media';

	/// en: 'Enter a title, actor, or keyword'
	String get enterTitleActorOrKeyword => 'Enter a title, actor, or keyword';

	/// en: 'Recent searches'
	String get recentSearches => 'Recent searches';

	/// en: 'Clear'
	String get clearHistory => 'Clear';

	late final TranslationsSearchFiltersEn filters = TranslationsSearchFiltersEn.internal(_root);

	/// en: 'Search failed'
	String get errorTitle => 'Search failed';

	/// en: 'Couldn't reach your servers. Check your connection and try again.'
	String get errorNetwork => 'Couldn\'t reach your servers. Check your connection and try again.';

	/// en: 'No servers available'
	String get noServersTitle => 'No servers available';

	/// en: 'Add or connect a server to search your media.'
	String get noServersBody => 'Add or connect a server to search your media.';

	/// en: 'Voice search'
	String get voiceSearch => 'Voice search';

	/// en: '${count} results'
	String resultCount({required Object count}) => '${count} results';

	/// en: '1 result'
	String get oneResult => '1 result';

	/// en: 'no results'
	String get noResultsShort => 'no results';

	/// en: 'Nothing found on your servers'
	String get nothingOnServersTitle => 'Nothing found on your servers';

	/// en: 'None of your ${count} media servers has a title like this.'
	String nothingOnServersBody({required Object count}) => 'None of your ${count} media servers has a title like this.';

	/// en: 'Your media server has no title like this.'
	String get nothingOnOneServerBody => 'Your media server has no title like this.';

	/// en: 'These results may be incomplete. What you are looking for may still be there.'
	String get resultsIncomplete => 'These results may be incomplete. What you are looking for may still be there.';

	/// en: 'Search on Requests'
	String get searchOnRequests => 'Search on Requests';
}

// Path: hotkeys
class TranslationsHotkeysEn {
	TranslationsHotkeysEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Set Shortcut for ${actionName}'
	String setShortcutFor({required Object actionName}) => 'Set Shortcut for ${actionName}';

	/// en: 'Clear shortcut'
	String get clearShortcut => 'Clear shortcut';

	/// en: 'No shortcut set'
	String get noShortcutSet => 'No shortcut set';

	/// en: 'Current shortcut:'
	String get currentShortcut => 'Current shortcut:';

	late final TranslationsHotkeysActionsEn actions = TranslationsHotkeysActionsEn.internal(_root);
}

// Path: fileInfo
class TranslationsFileInfoEn {
	TranslationsFileInfoEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'File Info'
	String get title => 'File Info';

	/// en: 'Video'
	String get video => 'Video';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'File'
	String get file => 'File';

	/// en: 'Advanced'
	String get advanced => 'Advanced';

	/// en: 'Codec'
	String get codec => 'Codec';

	/// en: 'Resolution'
	String get resolution => 'Resolution';

	/// en: 'Bitrate'
	String get bitrate => 'Bitrate';

	/// en: 'Frame Rate'
	String get frameRate => 'Frame Rate';

	/// en: 'Aspect Ratio'
	String get aspectRatio => 'Aspect Ratio';

	/// en: 'Profile'
	String get profile => 'Profile';

	/// en: 'Bit Depth'
	String get bitDepth => 'Bit Depth';

	/// en: 'Color Space'
	String get colorSpace => 'Color Space';

	/// en: 'Color Range'
	String get colorRange => 'Color Range';

	/// en: 'Color Primaries'
	String get colorPrimaries => 'Color Primaries';

	/// en: 'Chroma Subsampling'
	String get chromaSubsampling => 'Chroma Subsampling';

	/// en: 'Channels'
	String get channels => 'Channels';

	/// en: 'Subtitles'
	String get subtitles => 'Subtitles';

	/// en: 'Overall Bitrate'
	String get overallBitrate => 'Overall Bitrate';

	/// en: 'Path'
	String get path => 'Path';

	/// en: 'Size'
	String get size => 'Size';

	/// en: 'Container'
	String get container => 'Container';

	/// en: 'Duration'
	String get duration => 'Duration';

	/// en: 'Optimized for Streaming'
	String get optimizedForStreaming => 'Optimized for Streaming';

	/// en: '64-bit Offsets'
	String get has64bitOffsets => '64-bit Offsets';
}

// Path: detailActions
class TranslationsDetailActionsEn {
	TranslationsDetailActionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Watchlist'
	String get watchlist => 'Watchlist';

	/// en: 'Trailer'
	String get trailer => 'Trailer';

	/// en: 'Watched'
	String get watched => 'Watched';

	/// en: 'Download'
	String get download => 'Download';

	/// en: 'More'
	String get more => 'More';

	/// en: '${time} left'
	String timeLeft({required Object time}) => '${time} left';
}

// Path: mediaMenu
class TranslationsMediaMenuEn {
	TranslationsMediaMenuEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Add to Playlist / Collection'
	String get addToPlaylistOrCollection => 'Add to Playlist / Collection';

	/// en: 'Add to Playlist'
	String get addToPlaylist => 'Add to Playlist';

	/// en: 'Watch'
	String get watch => 'Watch';

	/// en: 'Manage'
	String get manage => 'Manage';

	/// en: 'More Ways to Watch'
	String get moreWaysToWatch => 'More Ways to Watch';

	/// en: 'Mark as Watched'
	String get markAsWatched => 'Mark as Watched';

	/// en: 'Mark as Unwatched'
	String get markAsUnwatched => 'Mark as Unwatched';

	/// en: 'Remove from Continue Watching'
	String get removeFromContinueWatching => 'Remove from Continue Watching';

	/// en: 'Hide from Continue Watching'
	String get hideFromContinueWatching => 'Hide from Continue Watching';

	/// en: 'On this device only'
	String get cwScopeThisDevice => 'On this device only';

	/// en: 'On all sources'
	String get cwScopeAllSources => 'On all sources';

	/// en: '${server} on the server, ${local} here only'
	String cwScopeMixed({required Object server, required Object local}) => '${server} on the server, ${local} here only';

	/// en: 'Partly on this device only'
	String get cwScopePartlyLocal => 'Partly on this device only';

	/// en: 'View details'
	String get viewDetails => 'View details';

	/// en: 'Go to series'
	String get goToSeries => 'Go to series';

	/// en: 'Shuffle Play'
	String get shufflePlay => 'Shuffle Play';

	/// en: 'Shuffle not available offline'
	String get shuffleNotAvailableOffline => 'Shuffle not available offline';

	/// en: 'File Info'
	String get fileInfo => 'File Info';

	/// en: 'Delete from server'
	String get deleteFromServer => 'Delete from server';

	/// en: 'Delete this media and its files from your server?'
	String get confirmDelete => 'Delete this media and its files from your server?';

	/// en: 'This includes all episodes and their files.'
	String get deleteMultipleWarning => 'This includes all episodes and their files.';

	/// en: 'Pleya Server erases the files from its storage. This cannot be undone.'
	String get pleyaServerDeletesFiles => 'Pleya Server erases the files from its storage. This cannot be undone.';

	/// en: 'File deletion is switched off on this Pleya Server. Nothing was deleted.'
	String get pleyaDeletionDisabled => 'File deletion is switched off on this Pleya Server. Nothing was deleted.';

	/// en: 'The storage of this title is mounted read-only on Pleya Server. Nothing was deleted.'
	String get pleyaDeletionReadOnly => 'The storage of this title is mounted read-only on Pleya Server. Nothing was deleted.';

	/// en: 'The folder of this title is also part of another library. Nothing was deleted.'
	String get pleyaDeletionRootOverlap => 'The folder of this title is also part of another library. Nothing was deleted.';

	/// en: 'Pleya Server is scanning this library. Nothing was deleted; try again after the scan.'
	String get pleyaDeletionScanInProgress => 'Pleya Server is scanning this library. Nothing was deleted; try again after the scan.';

	/// en: 'Pleya Server cannot reach the storage of this title right now. Nothing was deleted.'
	String get pleyaDeletionStorageUnavailable => 'Pleya Server cannot reach the storage of this title right now. Nothing was deleted.';

	/// en: 'Not everything was deleted: ${removed} files removed. These stayed: ${paths}'
	String pleyaDeletionIncomplete({required Object removed, required Object paths}) => 'Not everything was deleted: ${removed} files removed. These stayed: ${paths}';

	/// en: 'Media item deleted successfully'
	String get mediaDeletedSuccessfully => 'Media item deleted successfully';

	/// en: 'Failed to delete media item'
	String get mediaFailedToDelete => 'Failed to delete media item';

	/// en: 'Plex refused the deletion. Enable ‘Allow media deletion’ in Plex server settings and try again.'
	String get plexDeletionDisabled => 'Plex refused the deletion. Enable ‘Allow media deletion’ in Plex server settings and try again.';

	/// en: 'Plex could not delete this. Check on the server that Plex is allowed to delete the files (folder permissions, drive available).'
	String get plexDeletionFilesNotRemovable => 'Plex could not delete this. Check on the server that Plex is allowed to delete the files (folder permissions, drive available).';

	/// en: 'Plex refused the deletion. Check that ‘Allow media deletion’ is enabled in Plex server settings and that Plex is allowed to delete the files (folder permissions, drive available).'
	String get plexDeletionRefusedUnknown => 'Plex refused the deletion. Check that ‘Allow media deletion’ is enabled in Plex server settings and that Plex is allowed to delete the files (folder permissions, drive available).';

	/// en: 'The server refused the delete: this account may not delete media there. Allow deletion for this account in the server settings (in Jellyfin and Emby: ‘Allow media deletion’) and try again.'
	String get deletionForbidden => 'The server refused the delete: this account may not delete media there. Allow deletion for this account in the server settings (in Jellyfin and Emby: ‘Allow media deletion’) and try again.';

	/// en: 'Plex refused the delete: this account may not delete media on this server. Delete it from the account that owns the server.'
	String get plexDeletionForbidden => 'Plex refused the delete: this account may not delete media on this server. Delete it from the account that owns the server.';

	/// en: 'This item's server is not connected. Nothing was deleted.'
	String get deleteServerGone => 'This item\'s server is not connected. Nothing was deleted.';

	/// en: 'Rate'
	String get rate => 'Rate';

	/// en: 'Play from Beginning'
	String get playFromBeginning => 'Play from Beginning';

	/// en: 'Play Version...'
	String get playVersion => 'Play Version...';
}

// Path: rateSheet
class TranslationsRateSheetEn {
	TranslationsRateSheetEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Rate'
	String get title => 'Rate';

	/// en: 'Server'
	String get server => 'Server';

	/// en: '${rating} / 5'
	String starValue({required Object rating}) => '${rating} / 5';

	/// en: '${score} / 10'
	String scoreValue({required Object score}) => '${score} / 10';

	/// en: 'Set a score'
	String get setScore => 'Set a score';

	/// en: 'Not rated'
	String get notRated => 'Not rated';

	/// en: 'Liked'
	String get liked => 'Liked';

	/// en: 'Not liked'
	String get notLiked => 'Not liked';

	/// en: 'Saved'
	String get saved => 'Saved';

	/// en: 'No match found'
	String get notAvailable => 'No match found';

	/// en: 'Connect a tracker in Settings to rate there.'
	String get noConnectedTrackers => 'Connect a tracker in Settings to rate there.';
}

// Path: accessibility
class TranslationsAccessibilityEn {
	TranslationsAccessibilityEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Scroll through the page'
	String get scrollCrown => 'Scroll through the page';

	/// en: '${title}, movie'
	String mediaCardMovie({required Object title}) => '${title}, movie';

	/// en: '${title}, TV show'
	String mediaCardShow({required Object title}) => '${title}, TV show';

	/// en: '${title}, ${episodeInfo}'
	String mediaCardEpisode({required Object title, required Object episodeInfo}) => '${title}, ${episodeInfo}';

	/// en: '${title}, ${seasonInfo}'
	String mediaCardSeason({required Object title, required Object seasonInfo}) => '${title}, ${seasonInfo}';

	/// en: 'watched'
	String get mediaCardWatched => 'watched';

	/// en: '${percent} percent watched'
	String mediaCardPartiallyWatched({required Object percent}) => '${percent} percent watched';

	/// en: 'unwatched'
	String get mediaCardUnwatched => 'unwatched';

	/// en: 'Tap to play'
	String get tapToPlay => 'Tap to play';
}

// Path: tooltips
class TranslationsTooltipsEn {
	TranslationsTooltipsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Shuffle play'
	String get shufflePlay => 'Shuffle play';

	/// en: 'Play trailer'
	String get playTrailer => 'Play trailer';

	/// en: 'Mark as watched'
	String get markAsWatched => 'Mark as watched';

	/// en: 'Mark as unwatched'
	String get markAsUnwatched => 'Mark as unwatched';
}

// Path: videoControls
class TranslationsVideoControlsEn {
	TranslationsVideoControlsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Audio'
	String get audioLabel => 'Audio';

	/// en: 'Subtitles'
	String get subtitlesLabel => 'Subtitles';

	/// en: 'Preparing subtitles'
	String get subtitlesPreparing => 'Preparing subtitles';

	/// en: 'Subtitles could not be prepared'
	String get subtitlesPrepareFailed => 'Subtitles could not be prepared';

	/// en: 'Retry'
	String get subtitlesPrepareRetry => 'Retry';

	/// en: 'Reset to 0ms'
	String get resetToZero => 'Reset to 0ms';

	/// en: '+${amount}${unit}'
	String addTime({required Object amount, required Object unit}) => '+${amount}${unit}';

	/// en: '-${amount}${unit}'
	String minusTime({required Object amount, required Object unit}) => '-${amount}${unit}';

	/// en: '${label} plays later'
	String playsLater({required Object label}) => '${label} plays later';

	/// en: '${label} plays earlier'
	String playsEarlier({required Object label}) => '${label} plays earlier';

	/// en: 'No offset'
	String get noOffset => 'No offset';

	/// en: 'Letterbox'
	String get letterbox => 'Letterbox';

	/// en: 'Fill screen'
	String get fillScreen => 'Fill screen';

	/// en: 'Stretch'
	String get stretch => 'Stretch';

	/// en: 'Lock rotation'
	String get lockRotation => 'Lock rotation';

	/// en: 'Unlock rotation'
	String get unlockRotation => 'Unlock rotation';

	/// en: 'Timer Active'
	String get timerActive => 'Timer Active';

	/// en: 'Normal'
	String get playbackRateNormal => 'Normal';

	/// en: 'Active (${remaining})'
	String sleepTimerActive({required Object remaining}) => 'Active (${remaining})';

	/// en: 'Playback will pause in ${duration}'
	String playbackWillPauseIn({required Object duration}) => 'Playback will pause in ${duration}';

	/// en: 'End of current video'
	String get sleepTimerEndOfVideo => 'End of current video';

	/// en: 'Stop at'
	String get sleepTimerStopAtHeader => 'Stop at';

	/// en: 'Timer'
	String get sleepTimerDurationHeader => 'Timer';

	/// en: 'Playback will pause at the end of this video'
	String get playbackWillPauseAtEnd => 'Playback will pause at the end of this video';

	/// en: 'Still watching?'
	String get stillWatching => 'Still watching?';

	/// en: 'Pausing in ${seconds}s'
	String pausingIn({required Object seconds}) => 'Pausing in ${seconds}s';

	/// en: 'Continue'
	String get continueWatching => 'Continue';

	/// en: 'Auto-Play Next'
	String get autoPlayNext => 'Auto-Play Next';

	/// en: 'Play Next'
	String get playNext => 'Play Next';

	/// en: 'Next Episode'
	String get nextEpisode => 'Next Episode';

	/// en: 'Skip Intro'
	String get skipIntro => 'Skip Intro';

	/// en: 'Skip Credits'
	String get skipCredits => 'Skip Credits';

	/// en: 'Play'
	String get playButton => 'Play';

	/// en: 'Pause'
	String get pauseButton => 'Pause';

	/// en: 'Seek backward ${seconds} seconds'
	String seekBackwardButton({required Object seconds}) => 'Seek backward ${seconds} seconds';

	/// en: 'Seek forward ${seconds} seconds'
	String seekForwardButton({required Object seconds}) => 'Seek forward ${seconds} seconds';

	/// en: 'Previous episode'
	String get previousButton => 'Previous episode';

	/// en: 'Next episode'
	String get nextButton => 'Next episode';

	/// en: 'Previous chapter'
	String get previousChapterButton => 'Previous chapter';

	/// en: 'Next chapter'
	String get nextChapterButton => 'Next chapter';

	/// en: 'Mute'
	String get muteButton => 'Mute';

	/// en: 'Unmute'
	String get unmuteButton => 'Unmute';

	/// en: 'Playback Settings'
	String get settingsButton => 'Playback Settings';

	/// en: 'Audio & Subtitles'
	String get tracksButton => 'Audio & Subtitles';

	late final TranslationsVideoControlsTracksPanelEn tracksPanel = TranslationsVideoControlsTracksPanelEn.internal(_root);

	/// en: 'Chapters'
	String get chaptersButton => 'Chapters';

	/// en: 'Video versions'
	String get versionsButton => 'Video versions';

	/// en: 'Version & Quality'
	String get versionQualityButton => 'Version & Quality';

	/// en: 'Version'
	String get versionColumnHeader => 'Version';

	/// en: 'Quality'
	String get qualityColumnHeader => 'Quality';

	/// en: 'Original'
	String get qualityOriginal => 'Original';

	/// en: '${resolution}p ${bitrate} Mbps'
	String qualityPresetLabel({required Object resolution, required Object bitrate}) => '${resolution}p ${bitrate} Mbps';

	/// en: '~${bitrate} Mbps'
	String qualityBandwidthEstimate({required Object bitrate}) => '~${bitrate} Mbps';

	/// en: 'Transcoding unavailable — playing original quality'
	String get transcodeUnavailableFallback => 'Transcoding unavailable — playing original quality';

	/// en: 'Picture-in-Picture mode'
	String get pipButton => 'Picture-in-Picture mode';

	/// en: 'Aspect ratio'
	String get aspectRatioButton => 'Aspect ratio';

	/// en: 'Ambient lighting'
	String get ambientLighting => 'Ambient lighting';

	/// en: 'Subtle'
	String get ambientIntensitySubtle => 'Subtle';

	/// en: 'Balanced'
	String get ambientIntensityBalanced => 'Balanced';

	/// en: 'Bright'
	String get ambientIntensityBright => 'Bright';

	late final TranslationsVideoControlsTvPanelEn tvPanel = TranslationsVideoControlsTvPanelEn.internal(_root);

	/// en: 'Enter fullscreen'
	String get fullscreenButton => 'Enter fullscreen';

	/// en: 'Exit fullscreen'
	String get exitFullscreenButton => 'Exit fullscreen';

	/// en: 'Always on top'
	String get alwaysOnTopButton => 'Always on top';

	/// en: 'Rotation lock'
	String get rotationLockButton => 'Rotation lock';

	/// en: 'Lock screen'
	String get lockScreen => 'Lock screen';

	/// en: 'Screen lock'
	String get screenLockButton => 'Screen lock';

	/// en: 'Long press to unlock'
	String get longPressToUnlock => 'Long press to unlock';

	/// en: 'Video timeline'
	String get timelineSlider => 'Video timeline';

	/// en: 'Volume level'
	String get volumeSlider => 'Volume level';

	/// en: 'Volume is controlled by your audio device during passthrough'
	String get volumeHandledByDevice => 'Volume is controlled by your audio device during passthrough';

	/// en: 'Ends at ${time}'
	String endsAt({required Object time}) => 'Ends at ${time}';

	/// en: 'Playing in Picture-in-Picture'
	String get pipActive => 'Playing in Picture-in-Picture';

	/// en: 'Picture-in-picture failed to start'
	String get pipFailed => 'Picture-in-picture failed to start';

	/// en: 'Screenshot saved'
	String get screenshotSaved => 'Screenshot saved';

	/// en: 'Zoom ${percent}%'
	String zoomPercent({required Object percent}) => 'Zoom ${percent}%';

	late final TranslationsVideoControlsPipErrorsEn pipErrors = TranslationsVideoControlsPipErrorsEn.internal(_root);

	/// en: 'Chapters'
	String get chapters => 'Chapters';

	/// en: 'No chapters available'
	String get noChaptersAvailable => 'No chapters available';

	/// en: 'Queue'
	String get queue => 'Queue';

	/// en: 'No items in queue'
	String get noQueueItems => 'No items in queue';

	/// en: 'Search Subtitles'
	String get searchSubtitles => 'Search Subtitles';

	/// en: 'Language'
	String get language => 'Language';

	/// en: 'No subtitles found'
	String get noSubtitlesFound => 'No subtitles found';

	/// en: 'Downloaded'
	String get downloadedSubtitle => 'Downloaded';

	/// en: 'No subtitles available'
	String get noSubtitlesAvailable => 'No subtitles available';

	/// en: 'No audio tracks available'
	String get noAudioTracksAvailable => 'No audio tracks available';

	/// en: 'No tracks available'
	String get noTracksAvailable => 'No tracks available';

	/// en: 'Subtitle downloaded'
	String get subtitleDownloaded => 'Subtitle downloaded';

	/// en: 'Failed to download subtitle'
	String get subtitleDownloadFailed => 'Failed to download subtitle';

	/// en: 'Search languages...'
	String get searchLanguages => 'Search languages...';

	/// en: 'AirPlay'
	String get airplayButton => 'AirPlay';

	/// en: '(Forced)'
	String get forcedTrackSuffix => '(Forced)';
}

// Path: userStatus
class TranslationsUserStatusEn {
	TranslationsUserStatusEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Admin'
	String get admin => 'Admin';

	/// en: 'Restricted'
	String get restricted => 'Restricted';

	/// en: 'Protected'
	String get protected => 'Protected';

	/// en: 'CURRENT'
	String get current => 'CURRENT';
}

// Path: messages
class TranslationsMessagesEn {
	TranslationsMessagesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Marked as watched'
	String get markedAsWatched => 'Marked as watched';

	/// en: 'Marked as unwatched'
	String get markedAsUnwatched => 'Marked as unwatched';

	/// en: 'Marked as watched (will sync when online)'
	String get markedAsWatchedOffline => 'Marked as watched (will sync when online)';

	/// en: 'Marked as unwatched (will sync when online)'
	String get markedAsUnwatchedOffline => 'Marked as unwatched (will sync when online)';

	/// en: 'Auto-removed: ${title}'
	String autoRemovedWatchedDownload({required Object title}) => 'Auto-removed: ${title}';

	/// en: 'Removed from Continue Watching'
	String get removedFromContinueWatching => 'Removed from Continue Watching';

	/// en: 'Hidden from Continue Watching'
	String get hiddenFromContinueWatching => 'Hidden from Continue Watching';

	/// en: 'Error'
	String get errorLoading => 'Error';

	/// en: 'File information not available'
	String get fileInfoNotAvailable => 'File information not available';

	/// en: 'Error loading file info'
	String get errorLoadingFileInfo => 'Error loading file info';

	/// en: 'Error loading series'
	String get errorLoadingSeries => 'Error loading series';

	/// en: 'Music playback is not yet supported'
	String get musicNotSupported => 'Music playback is not yet supported';

	/// en: 'No description available'
	String get noDescriptionAvailable => 'No description available';

	/// en: 'No profiles available'
	String get noProfilesAvailable => 'No profiles available';

	/// en: 'Contact your server administrator to add profiles'
	String get contactAdminForProfiles => 'Contact your server administrator to add profiles';

	/// en: 'Unable to determine library section for this item'
	String get unableToDetermineLibrarySection => 'Unable to determine library section for this item';

	/// en: 'Logs cleared'
	String get logsCleared => 'Logs cleared';

	/// en: 'Logs copied to clipboard'
	String get logsCopied => 'Logs copied to clipboard';

	/// en: 'No logs available'
	String get noLogsAvailable => 'No logs available';

	/// en: 'Scanning "${title}"...'
	String libraryScanning({required Object title}) => 'Scanning "${title}"...';

	/// en: 'Library scan started for "${title}"'
	String libraryScanStarted({required Object title}) => 'Library scan started for "${title}"';

	/// en: 'Failed to scan library'
	String get libraryScanFailed => 'Failed to scan library';

	/// en: 'Refreshing metadata for "${title}"...'
	String metadataRefreshing({required Object title}) => 'Refreshing metadata for "${title}"...';

	/// en: 'Metadata refresh started for "${title}"'
	String metadataRefreshStarted({required Object title}) => 'Metadata refresh started for "${title}"';

	/// en: 'Failed to refresh metadata'
	String get metadataRefreshFailed => 'Failed to refresh metadata';

	/// en: 'Are you sure you want to logout?'
	String get logoutConfirm => 'Are you sure you want to logout?';

	/// en: 'No seasons found'
	String get noSeasonsFound => 'No seasons found';

	/// en: 'Couldn't load seasons'
	String get seasonsLoadFailed => 'Couldn\'t load seasons';

	/// en: 'No episodes found in first season'
	String get noEpisodesFound => 'No episodes found in first season';

	/// en: 'No episodes found'
	String get noEpisodesFoundGeneral => 'No episodes found';

	/// en: 'Couldn't load episodes'
	String get episodesLoadFailed => 'Couldn\'t load episodes';

	/// en: 'No results found'
	String get noResultsFound => 'No results found';

	/// en: 'Sleep timer set for ${label}'
	String sleepTimerSet({required Object label}) => 'Sleep timer set for ${label}';

	/// en: 'No items available'
	String get noItemsAvailable => 'No items available';

	/// en: 'Failed to create play queue - no items'
	String get failedToCreatePlayQueueNoItems => 'Failed to create play queue - no items';

	/// en: 'Failed to ${action}'
	String failedPlayback({required Object action}) => 'Failed to ${action}';

	/// en: 'Switching to compatible player...'
	String get switchingToCompatiblePlayer => 'Switching to compatible player...';

	/// en: 'Playback failed'
	String get serverLimitTitle => 'Playback failed';

	/// en: 'Server error (HTTP 500). A bandwidth/transcoding limit likely rejected this session. Ask the owner to adjust it.'
	String get serverLimitBody => 'Server error (HTTP 500). A bandwidth/transcoding limit likely rejected this session. Ask the owner to adjust it.';

	/// en: '(one) {This server lets ${n} device watch at once with this account, and that number is reached. Stop or close the player on another device and try again.} (other) {This server lets ${n} devices watch at once with this account, and that number is reached. Stop or close the player on another device and try again.}'
	String deviceLimitBody({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'This server lets ${n} device watch at once with this account, and that number is reached. Stop or close the player on another device and try again.',
		other: 'This server lets ${n} devices watch at once with this account, and that number is reached. Stop or close the player on another device and try again.',
	);

	/// en: 'This server already has as many devices watching with this account as it allows. Stop or close the player on another device and try again.'
	String get deviceLimitBodyUnknown => 'This server already has as many devices watching with this account as it allows. Stop or close the player on another device and try again.';

	/// en: 'The server no longer gives this video to this device. Try again to continue where you were.'
	String get streamLostBody => 'The server no longer gives this video to this device. Try again to continue where you were.';

	/// en: 'Logs uploaded'
	String get logsUploaded => 'Logs uploaded';

	/// en: 'Failed to upload logs'
	String get logsUploadFailed => 'Failed to upload logs';

	/// en: 'The log is too large to upload. Clear it, reproduce the problem, and upload again.'
	String get logsUploadTooLarge => 'The log is too large to upload. Clear it, reproduce the problem, and upload again.';

	/// en: 'Uploaded too soon after the last one. Try again in ${seconds} seconds.'
	String logsUploadRateLimited({required Object seconds}) => 'Uploaded too soon after the last one. Try again in ${seconds} seconds.';

	/// en: 'The log server refused the upload (HTTP ${status}).'
	String logsUploadRefused({required Object status}) => 'The log server refused the upload (HTTP ${status}).';

	/// en: 'The log server ran into a problem (HTTP ${status}). Try again later.'
	String logsUploadServerError({required Object status}) => 'The log server ran into a problem (HTTP ${status}). Try again later.';

	/// en: 'Could not reach the log server. Check your connection and try again.'
	String get logsUploadNetworkError => 'Could not reach the log server. Check your connection and try again.';

	/// en: 'Log ID'
	String get logId => 'Log ID';

	/// en: 'DVD discs aren't supported on this device.'
	String get dvdNotSupported => 'DVD discs aren\'t supported on this device.';

	/// en: 'This disc format isn't supported on this device.'
	String get discNotSupported => 'This disc format isn\'t supported on this device.';
}

// Path: subtitlingStyling
class TranslationsSubtitlingStylingEn {
	TranslationsSubtitlingStylingEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Text'
	String get text => 'Text';

	/// en: 'Border'
	String get border => 'Border';

	/// en: 'Background'
	String get background => 'Background';

	/// en: 'Font Size'
	String get fontSize => 'Font Size';

	/// en: 'Text Color'
	String get textColor => 'Text Color';

	/// en: 'Border Size'
	String get borderSize => 'Border Size';

	/// en: 'Border Color'
	String get borderColor => 'Border Color';

	/// en: 'Background Opacity'
	String get backgroundOpacity => 'Background Opacity';

	/// en: 'Background Color'
	String get backgroundColor => 'Background Color';

	/// en: 'Position'
	String get position => 'Position';

	/// en: 'ASS Override'
	String get assOverride => 'ASS Override';

	/// en: 'Bold'
	String get bold => 'Bold';

	/// en: 'Italic'
	String get italic => 'Italic';

	/// en: 'Render Resolution'
	String get renderResolution => 'Render Resolution';

	/// en: 'Screen resolution'
	String get renderResolutionScreen => 'Screen resolution';

	/// en: 'Video resolution'
	String get renderResolutionVideo => 'Video resolution';
}

// Path: mpvConfig
class TranslationsMpvConfigEn {
	TranslationsMpvConfigEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'mpv.conf'
	String get title => 'mpv.conf';

	/// en: 'Advanced video player settings'
	String get description => 'Advanced video player settings';

	/// en: 'Presets'
	String get presets => 'Presets';

	/// en: 'No saved presets'
	String get noPresets => 'No saved presets';

	/// en: 'Save as Preset...'
	String get saveAsPreset => 'Save as Preset...';

	/// en: 'Preset Name'
	String get presetName => 'Preset Name';

	/// en: 'Enter a name for this preset'
	String get presetNameHint => 'Enter a name for this preset';

	/// en: 'Load'
	String get loadPreset => 'Load';

	/// en: 'Delete'
	String get deletePreset => 'Delete';

	/// en: 'Preset saved'
	String get presetSaved => 'Preset saved';

	/// en: 'Preset loaded'
	String get presetLoaded => 'Preset loaded';

	/// en: 'Preset deleted'
	String get presetDeleted => 'Preset deleted';

	/// en: 'Are you sure you want to delete this preset?'
	String get confirmDeletePreset => 'Are you sure you want to delete this preset?';

	/// en: 'gpu-api=vulkan hwdec=auto # comment'
	String get configPlaceholder => 'gpu-api=vulkan\nhwdec=auto\n# comment';
}

// Path: dialog
class TranslationsDialogEn {
	TranslationsDialogEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Confirm Action'
	String get confirmAction => 'Confirm Action';
}

// Path: profiles
class TranslationsProfilesEn {
	TranslationsProfilesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Add Pleya profile'
	String get addPleyaProfile => 'Add Pleya profile';

	/// en: 'Switching profile…'
	String get switchingProfile => 'Switching profile…';

	/// en: 'Delete this profile?'
	String get deleteThisProfileTitle => 'Delete this profile?';

	/// en: 'Remove ${displayName}. Connections aren't affected.'
	String deleteThisProfileMessage({required Object displayName}) => 'Remove ${displayName}. Connections aren\'t affected.';

	/// en: 'Active'
	String get active => 'Active';

	/// en: 'Manage'
	String get manage => 'Manage';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Sign out'
	String get signOut => 'Sign out';

	/// en: 'Sign out of Plex?'
	String get signOutPlexTitle => 'Sign out of Plex?';

	/// en: 'Remove ${displayName} and all Plex Home users? Sign back in anytime. Downloads from this account stay on this device and keep taking up space.'
	String signOutPlexMessage({required Object displayName}) => 'Remove ${displayName} and all Plex Home users? Sign back in anytime. Downloads from this account stay on this device and keep taking up space.';

	/// en: 'Signed out of Plex.'
	String get signedOutPlex => 'Signed out of Plex.';

	/// en: 'Sign out failed.'
	String get signOutFailed => 'Sign out failed.';

	/// en: 'Profiles'
	String get sectionTitle => 'Profiles';

	/// en: 'Add profiles to mix managed users and local identities'
	String get summarySingle => 'Add profiles to mix managed users and local identities';

	/// en: '${count} profiles'
	String summaryMultiple({required Object count}) => '${count} profiles';

	/// en: 'Remove connection?'
	String get removeConnectionTitle => 'Remove connection?';

	/// en: 'Remove ${displayName}'s access to ${connectionLabel}. Other profiles keep it.'
	String removeConnectionMessage({required Object displayName, required Object connectionLabel}) => 'Remove ${displayName}\'s access to ${connectionLabel}. Other profiles keep it.';

	/// en: 'Delete profile?'
	String get deleteProfileTitle => 'Delete profile?';

	/// en: 'Remove ${displayName} and its connections. Servers stay available.'
	String deleteProfileMessage({required Object displayName}) => 'Remove ${displayName} and its connections. Servers stay available.';

	/// en: 'Profile name'
	String get profileNameLabel => 'Profile name';

	/// en: 'PIN protection'
	String get pinProtectionLabel => 'PIN protection';

	/// en: 'PIN managed by Plex. Edit on plex.tv.'
	String get pinManagedByPlex => 'PIN managed by Plex. Edit on plex.tv.';

	/// en: 'No PIN set. To require one, edit the home user on plex.tv.'
	String get noPinSetEditOnPlex => 'No PIN set. To require one, edit the home user on plex.tv.';

	/// en: 'Set PIN'
	String get setPin => 'Set PIN';

	/// en: 'Set PIN'
	String get setPinTitle => 'Set PIN';

	/// en: 'Confirm PIN'
	String get confirmPinTitle => 'Confirm PIN';

	/// en: 'PIN set'
	String get pinSet => 'PIN set';

	/// en: 'Change'
	String get changePin => 'Change';

	/// en: 'Remove'
	String get removePin => 'Remove';

	/// en: 'Connections'
	String get connectionsLabel => 'Connections';

	/// en: 'Add'
	String get add => 'Add';

	/// en: 'Delete profile'
	String get deleteProfileButton => 'Delete profile';

	/// en: 'No connections — add one to use this profile.'
	String get noConnectionsHint => 'No connections — add one to use this profile.';

	/// en: 'No connections'
	String get noConnections => 'No connections';

	/// en: 'Plex Home account'
	String get plexHomeAccount => 'Plex Home account';

	/// en: 'Default'
	String get connectionDefault => 'Default';

	/// en: 'as ${displayName}'
	String connectionAs({required Object displayName}) => 'as ${displayName}';

	/// en: 'Make default'
	String get makeDefault => 'Make default';

	/// en: 'Remove'
	String get removeConnection => 'Remove';

	/// en: 'Profile renamed.'
	String get profileRenamed => 'Profile renamed.';

	/// en: 'Add to ${displayName}'
	String borrowAddTo({required Object displayName}) => 'Add to ${displayName}';

	/// en: 'Borrow another profile's connection. PIN-protected profiles require a PIN.'
	String get borrowExplain => 'Borrow another profile\'s connection. PIN-protected profiles require a PIN.';

	/// en: 'Nothing to borrow yet.'
	String get borrowEmpty => 'Nothing to borrow yet.';

	/// en: 'Connect Plex or Jellyfin to another profile first.'
	String get borrowEmptySubtitle => 'Connect Plex or Jellyfin to another profile first.';

	/// en: 'From ${displayName}'
	String borrowFromProfile({required Object displayName}) => 'From ${displayName}';

	/// en: 'Connection borrowed.'
	String get borrowConnectionBorrowed => 'Connection borrowed.';

	/// en: 'Failed to borrow connection.'
	String get borrowFailed => 'Failed to borrow connection.';

	/// en: 'Incorrect PIN.'
	String get incorrectPin => 'Incorrect PIN.';

	/// en: 'This PIN can only be checked with an internet connection. Try again when you're online.'
	String get plexPinNeedsInternet => 'This PIN can only be checked with an internet connection. Try again when you\'re online.';

	/// en: 'Plex sign-in expired'
	String get plexSignInExpiredTitle => 'Plex sign-in expired';

	/// en: 'Plex no longer accepts the sign-in of ${account}. Sign in again to that account, then choose your profile.'
	String plexSignInExpiredMessage({required Object account}) => 'Plex no longer accepts the sign-in of ${account}. Sign in again to that account, then choose your profile.';

	/// en: 'Sign in to ${account}.'
	String plexSignInAgainAs({required Object account}) => 'Sign in to ${account}.';

	/// en: 'Sign in with the account that is already connected here: ${account}. Nothing was changed.'
	String plexSignInOtherAccount({required Object account}) => 'Sign in with the account that is already connected here: ${account}. Nothing was changed.';

	/// en: 'Too many attempts. Try again in ${seconds} seconds.'
	String tooManyPinAttempts({required Object seconds}) => 'Too many attempts. Try again in ${seconds} seconds.';

	/// en: 'Incorrect PIN. Please try again.'
	String get incorrectPinTryAgain => 'Incorrect PIN. Please try again.';

	/// en: 'Source profile is missing its parent account.'
	String get sourceProfileMissingParentAccount => 'Source profile is missing its parent account.';

	/// en: 'Failed to verify PIN.'
	String get failedToVerifyPin => 'Failed to verify PIN.';

	/// en: 'New profile'
	String get newProfile => 'New profile';

	/// en: 'e.g. Guests, Kids, Family Room'
	String get profileNameHint => 'e.g. Guests, Kids, Family Room';

	/// en: 'PIN protection (optional)'
	String get pinProtectionOptional => 'PIN protection (optional)';

	/// en: '4-digit PIN required to switch profiles.'
	String get pinExplain => '4-digit PIN required to switch profiles.';

	/// en: 'Continue'
	String get continueButton => 'Continue';

	/// en: 'PINs don't match'
	String get pinsDontMatch => 'PINs don\'t match';

	/// en: 'Failed to initialize profile services'
	String get initializeServicesFailed => 'Failed to initialize profile services';
}

// Path: connections
class TranslationsConnectionsEn {
	TranslationsConnectionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Connections'
	String get sectionTitle => 'Connections';

	/// en: 'Add connection'
	String get addConnection => 'Add connection';

	/// en: 'Sign in with Plex or connect a Jellyfin server'
	String get addConnectionSubtitleNoProfile => 'Sign in with Plex or connect a Jellyfin server';

	/// en: 'Add to ${displayName}: Plex, Jellyfin, or another profile connection'
	String addConnectionSubtitleScoped({required Object displayName}) => 'Add to ${displayName}: Plex, Jellyfin, or another profile connection';

	/// en: 'Session expired for ${name}'
	String sessionExpiredOne({required Object name}) => 'Session expired for ${name}';

	/// en: 'Session expired for ${count} servers'
	String sessionExpiredMany({required Object count}) => 'Session expired for ${count} servers';

	/// en: 'Sign in again'
	String get signInAgain => 'Sign in again';

	/// en: 'Edit Jellyfin connection'
	String get editJellyfinTitle => 'Edit Jellyfin connection';

	/// en: 'Edit Emby connection'
	String get editEmbyTitle => 'Edit Emby connection';

	/// en: 'Add or remove URLs for ${serverName}. Pleya will use the reachable URL with the lowest latency.'
	String editJellyfinIntro({required Object serverName}) => 'Add or remove URLs for ${serverName}. Pleya will use the reachable URL with the lowest latency.';

	/// en: 'Sources on this device'
	String get localSources => 'Sources on this device';

	/// en: 'Remove source'
	String get removeSource => 'Remove source';

	/// en: 'Remove "$name" from this device? Downloaded items are kept.'
	String removeSourceConfirm({required Object name}) => 'Remove "${name}" from this device? Downloaded items are kept.';

	/// en: 'Pleya Servers'
	String get pleyaServers => 'Pleya Servers';

	/// en: 'Disconnect'
	String get disconnectServer => 'Disconnect';

	/// en: 'Disconnect from "$name"? The sign-in for this server is removed from this device. Downloaded items are kept.'
	String disconnectServerConfirm({required Object name}) => 'Disconnect from "${name}"? The sign-in for this server is removed from this device. Downloaded items are kept.';

	/// en: 'Sign-in required'
	String get reauthRequired => 'Sign-in required';
}

// Path: discover
class TranslationsDiscoverEn {
	TranslationsDiscoverEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Discussions'
	String get discussions => 'Discussions';

	/// en: 'S${number}'
	String seasonBadge({required Object number}) => 'S${number}';

	/// en: '(one) {${n} like} (other) {${n} likes}'
	String commentLikes({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '${n} like',
		other: '${n} likes',
	);

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'Audio stream'
	String get audioStream => 'Audio stream';

	/// en: 'Subtitles'
	String get subtitlesRow => 'Subtitles';

	/// en: 'Manage'
	String get manageTitle => 'Manage';

	/// en: 'Discover'
	String get title => 'Discover';

	/// en: 'For you'
	String get forYou => 'For you';

	/// en: 'Switch Profile'
	String get switchProfile => 'Switch Profile';

	/// en: 'No content available'
	String get noContentAvailable => 'No content available';

	/// en: 'Add some media to your libraries'
	String get addMediaToLibraries => 'Add some media to your libraries';

	/// en: 'Continue Watching'
	String get continueWatching => 'Continue Watching';

	/// en: 'Continue Watching in ${library}'
	String continueWatchingIn({required Object library}) => 'Continue Watching in ${library}';

	/// en: 'Next Up'
	String get nextUp => 'Next Up';

	/// en: 'Next Up in ${library}'
	String nextUpIn({required Object library}) => 'Next Up in ${library}';

	/// en: 'Recently Added'
	String get recentlyAdded => 'Recently Added';

	/// en: 'Recently Released'
	String get recentlyReleased => 'Recently Released';

	/// en: 'Recently Added in ${library}'
	String recentlyAddedIn({required Object library}) => 'Recently Added in ${library}';

	/// en: 'S${season}E${episode}'
	String playEpisode({required Object season, required Object episode}) => 'S${season}E${episode}';

	/// en: 'Overview'
	String get overview => 'Overview';

	/// en: 'Read more'
	String get readMore => 'Read more';

	/// en: 'Read the full overview'
	String get readMoreSemantic => 'Read the full overview';

	/// en: 'Cast'
	String get cast => 'Cast';

	/// en: '${count} episodes · ${watched} watched'
	String episodeCountWatched({required Object count, required Object watched}) => '${count} episodes · ${watched} watched';

	/// en: 'Trailers & Extras'
	String get extras => 'Trailers & Extras';

	/// en: 'Studio'
	String get studio => 'Studio';

	/// en: 'Rating'
	String get rating => 'Rating';

	/// en: 'Movie'
	String get movie => 'Movie';

	/// en: 'Watched'
	String get watched => 'Watched';

	/// en: 'TV Show'
	String get tvShow => 'TV Show';

	/// en: '${minutes} min left'
	String minutesLeft({required Object minutes}) => '${minutes} min left';

	/// en: 'Next episode'
	String get nextEpisodeStatus => 'Next episode';

	/// en: 'New episode'
	String get newEpisodeStatus => 'New episode';

	/// en: 'New season'
	String get newSeasonStatus => 'New season';

	/// en: 'Resume series'
	String get cwSectionResumeShows => 'Resume series';

	/// en: 'Resume films'
	String get cwSectionResumeMovies => 'Resume films';

	/// en: 'Next episodes'
	String get cwSectionNextEpisodes => 'Next episodes';

	/// en: 'Started earlier'
	String get cwSectionStale => 'Started earlier';

	/// en: 'Hidden items'
	String get hiddenItems => 'Hidden items';

	/// en: 'Restore'
	String get restoreHidden => 'Restore';

	/// en: 'Hidden on this device only. Restore puts a title back in Continue Watching.'
	String get hiddenItemsHint => 'Hidden on this device only. Restore puts a title back in Continue Watching.';

	late final TranslationsDiscoverWatchedAgoEn watchedAgo = TranslationsDiscoverWatchedAgoEn.internal(_root);

	/// en: 'More Like This'
	String get moreLikeThis => 'More Like This';

	/// en: 'Because you watched ${title}'
	String becauseYouWatched({required Object title}) => 'Because you watched ${title}';

	/// en: 'Because you're watching ${title}'
	String becauseYouAreWatching({required Object title}) => 'Because you\'re watching ${title}';

	/// en: 'Recently Added Shows'
	String get latestShows => 'Recently Added Shows';

	/// en: 'Top Rated'
	String get topRated => 'Top Rated';

	/// en: 'Something Different'
	String get somethingDifferent => 'Something Different';

	/// en: 'Top Picks for You'
	String get topPicksForYou => 'Top Picks for You';

	/// en: 'Because you like ${genre}'
	String becauseYouLike({required Object genre}) => 'Because you like ${genre}';

	/// en: 'More with ${name}'
	String moreWithActor({required Object name}) => 'More with ${name}';

	/// en: 'More from ${name}'
	String moreFromDirector({required Object name}) => 'More from ${name}';

	/// en: 'Hidden Gems'
	String get hiddenGems => 'Hidden Gems';

	/// en: 'Watched by ${names}'
	String watchedBy({required Object names}) => 'Watched by ${names}';

	/// en: 'You'
	String get watchedByYou => 'You';

	/// en: 'and'
	String get watchedByAnd => 'and';

	/// en: '${count} others'
	String watchedByOthers({required Object count}) => '${count} others';

	/// en: 'Played ${count} times'
	String statsPlays({required Object count}) => 'Played ${count} times';

	/// en: 'by ${count} people'
	String statsViewers({required Object count}) => 'by ${count} people';

	/// en: '${duration} watched'
	String statsWatchTime({required Object duration}) => '${duration} watched';

	/// en: '${count} in the last 30 days'
	String statsRecent({required Object count}) => '${count} in the last 30 days';

	/// en: 'Watching this show: ${names}'
	String watchingSeriesBy({required Object names}) => 'Watching this show: ${names}';

	/// en: 'Activity by ${names}'
	String activityBy({required Object names}) => 'Activity by ${names}';

	/// en: 'you'
	String get activityByYou => 'you';

	/// en: 'Played ${count}×'
	String activityPlays({required Object count}) => 'Played ${count}×';

	/// en: '${count} viewers'
	String activityViewers({required Object count}) => '${count} viewers';

	/// en: 'You're at S${season} E${episode}'
	String activityOwnProgress({required Object season, required Object episode}) => 'You\'re at S${season} E${episode}';

	/// en: 'Subtitles'
	String get techSubtitles => 'Subtitles';

	/// en: 'Next episode · S${season} E${episode}'
	String techEpisode({required Object season, required Object episode}) => 'Next episode · S${season} E${episode}';

	/// en: '(one) {1 season} (other) {${n} seasons}'
	String seasonsHeading({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 season',
		other: '${n} seasons',
	);

	/// en: '(one) {1 episode} (other) {${n} episodes}'
	String seasonEpisodes({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 episode',
		other: '${n} episodes',
	);

	/// en: '${count} left to watch'
	String seasonEpisodesLeft({required Object count}) => '${count} left to watch';

	/// en: '${title} · applies to this film'
	String trackScopeMovie({required Object title}) => '${title} · applies to this film';

	/// en: '${title} · for this series'
	String trackScopeSeries({required Object title}) => '${title} · for this series';

	/// en: 'Your choice is remembered and used when you press Resume or Play.'
	String get trackChoiceNote => 'Your choice is remembered and used when you press Resume or Play.';

	/// en: 'Not remembered. Applies when you play from this page; your profile language comes first.'
	String get trackChoiceNoteOnce => 'Not remembered. Applies when you play from this page; your profile language comes first.';

	/// en: 'Rotten Tomatoes critics'
	String get scoreRtCritics => 'Rotten Tomatoes critics';

	/// en: 'Rotten Tomatoes audience'
	String get scoreRtAudience => 'Rotten Tomatoes audience';

	/// en: 'Community score'
	String get scoreCommunity => 'Community score';

	/// en: 'Cast & Crew'
	String get castAndCrew => 'Cast & Crew';

	/// en: 'Ratings & Reviews'
	String get ratingsAndReviews => 'Ratings & Reviews';

	/// en: 'Series'
	String get seriesTab => 'Series';

	/// en: 'E${number}'
	String episodeBadge({required Object number}) => 'E${number}';

	/// en: 'Directed by ${names}'
	String directedBy({required Object names}) => 'Directed by ${names}';

	/// en: 'Trailer'
	String get trailer => 'Trailer';

	/// en: 'Extra'
	String get extra => 'Extra';

	/// en: 'Reviews'
	String get reviews => 'Reviews';

	/// en: 'Read at source'
	String get reviewOpenSource => 'Read at source';
}

// Path: mobileDetail
class TranslationsMobileDetailEn {
	TranslationsMobileDetailEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Similar'
	String get similarTab => 'Similar';

	/// en: 'Extras'
	String get extrasTab => 'Extras';
}

// Path: errors
class TranslationsErrorsEn {
	TranslationsErrorsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Search failed'
	String get searchFailed => 'Search failed';

	/// en: 'Connection timeout while loading ${context}'
	String connectionTimeout({required Object context}) => 'Connection timeout while loading ${context}';

	/// en: 'Unable to connect to media server'
	String get connectionFailed => 'Unable to connect to media server';

	/// en: 'Failed to load ${context}'
	String failedToLoad({required Object context}) => 'Failed to load ${context}';

	/// en: 'No client available'
	String get noClientAvailable => 'No client available';

	/// en: 'Authentication failed'
	String get authenticationFailed => 'Authentication failed';

	/// en: 'Could not launch auth URL'
	String get couldNotLaunchUrl => 'Could not launch auth URL';

	/// en: 'Please enter a token'
	String get pleaseEnterToken => 'Please enter a token';

	/// en: 'Invalid token'
	String get invalidToken => 'Invalid token';

	/// en: 'Failed to verify token'
	String get failedToVerifyToken => 'Failed to verify token';

	/// en: 'Failed to switch to ${displayName}'
	String failedToSwitchProfile({required Object displayName}) => 'Failed to switch to ${displayName}';

	/// en: 'Failed to delete ${displayName}'
	String failedToDeleteProfile({required Object displayName}) => 'Failed to delete ${displayName}';

	/// en: 'Couldn't update rating'
	String get failedToRate => 'Couldn\'t update rating';

	/// en: 'Something went wrong. Try again.'
	String get somethingWentWrongTryAgain => 'Something went wrong. Try again.';

	/// en: 'Couldn't load ${context}. Try again.'
	String couldNotLoad({required Object context}) => 'Couldn\'t load ${context}. Try again.';
}

// Path: notices
class TranslationsNoticesEn {
	TranslationsNoticesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'The server hasn't responded yet'
	String get serverSilentTitle => 'The server hasn\'t responded yet';

	/// en: 'Waiting for the server'
	String get serverSilentWaitingTitle => 'Waiting for the server';

	/// en: 'The server you chose is still silent. If you choose Play now, Pleya may use another server.'
	String get serverSilentFromStartBody => 'The server you chose is still silent. If you choose Play now, Pleya may use another server.';

	/// en: 'Pleya doesn't know yet where you left off. If you choose Play now, you may lose newer progress from another device.'
	String get serverSilentBody => 'Pleya doesn\'t know yet where you left off. If you choose Play now, you may lose newer progress from another device.';

	/// en: 'Keep waiting'
	String get serverSilentKeepWaiting => 'Keep waiting';

	/// en: 'Play now'
	String get serverSilentPlayNow => 'Play now';

	/// en: 'Connection timed out'
	String get connectionTimeoutTitle => 'Connection timed out';

	/// en: '${context} took too long to respond'
	String connectionTimeoutBody({required Object context}) => '${context} took too long to respond';

	/// en: 'Can't connect'
	String get connectionFailedTitle => 'Can\'t connect';

	/// en: '${serverName} isn't responding'
	String connectionFailedBody({required Object serverName}) => '${serverName} isn\'t responding';

	/// en: 'Couldn't load ${context}'
	String couldNotLoadTitle({required Object context}) => 'Couldn\'t load ${context}';

	/// en: 'Something went wrong'
	String get genericErrorTitle => 'Something went wrong';

	/// en: 'Sign-in failed'
	String get authFailedTitle => 'Sign-in failed';

	/// en: 'Starting playback'
	String get playbackStartingTitle => 'Starting playback';

	/// en: 'Playback stopped'
	String get playbackStoppedTitle => 'Playback stopped';

	/// en: 'File not available'
	String get playbackFileUnavailableTitle => 'File not available';

	/// en: 'The server can't reach the video file. Check that the drive or folder it's on is still connected.'
	String get playbackFileUnavailableBody => 'The server can\'t reach the video file. Check that the drive or folder it\'s on is still connected.';

	/// en: 'This part of the video isn't available right now'
	String get playbackSegmentUnavailableBody => 'This part of the video isn\'t available right now';

	/// en: 'Lost connection to the server'
	String get playbackConnectionLostBody => 'Lost connection to the server';

	/// en: 'This file's format isn't supported on this device'
	String get playbackCodecUnsupportedBody => 'This file\'s format isn\'t supported on this device';

	/// en: 'The server hit an error while transcoding'
	String get playbackServerErrorBody => 'The server hit an error while transcoding';
}

// Path: libraries
class TranslationsLibrariesEn {
	TranslationsLibrariesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Select: pick up/drop · ↑↓: move · Menu: done'
	String get cinemaReorderHint => 'Select: pick up/drop · ↑↓: move · Menu: done';

	/// en: 'Visible'
	String get cinemaVisible => 'Visible';

	/// en: 'Hidden in this profile'
	String get cinemaHidden => 'Hidden in this profile';

	/// en: 'Select for library options'
	String get cinemaOptionsHint => 'Select for library options';

	/// en: 'One library.'
	String get cinemaSummaryTitle => 'One library.';

	/// en: 'All options with Select.'
	String get cinemaSummaryHint => 'All options with Select.';

	/// en: 'Browse alphabetically'
	String get alphabetScrubber => 'Browse alphabetically';

	/// en: 'Libraries'
	String get title => 'Libraries';

	/// en: 'Library'
	String get fallbackTitle => 'Library';

	/// en: '${count} items'
	String itemCount({required Object count}) => '${count} items';

	/// en: '1 item'
	String get oneItem => '1 item';

	/// en: 'Scan Library Files'
	String get scanLibraryFiles => 'Scan Library Files';

	/// en: 'Scan Library'
	String get scanLibrary => 'Scan Library';

	/// en: 'Analyze'
	String get analyze => 'Analyze';

	/// en: 'Analyze Library'
	String get analyzeLibrary => 'Analyze Library';

	/// en: 'Refresh Metadata'
	String get refreshMetadata => 'Refresh Metadata';

	/// en: 'Empty Trash'
	String get emptyTrash => 'Empty Trash';

	/// en: 'Emptying trash for "${title}"...'
	String emptyingTrash({required Object title}) => 'Emptying trash for "${title}"...';

	/// en: 'Trash emptied for "${title}"'
	String trashEmptied({required Object title}) => 'Trash emptied for "${title}"';

	/// en: 'Failed to empty trash'
	String get failedToEmptyTrash => 'Failed to empty trash';

	/// en: 'Analyzing "${title}"...'
	String analyzing({required Object title}) => 'Analyzing "${title}"...';

	/// en: 'Analysis started for "${title}"'
	String analysisStarted({required Object title}) => 'Analysis started for "${title}"';

	/// en: 'Failed to analyze library'
	String get failedToAnalyze => 'Failed to analyze library';

	/// en: 'Failed to refresh metadata'
	String get failedToRefreshMetadata => 'Failed to refresh metadata';

	/// en: 'Failed to scan library'
	String get failedToScan => 'Failed to scan library';

	/// en: 'No libraries found'
	String get noLibrariesFound => 'No libraries found';

	/// en: 'All libraries are hidden'
	String get allLibrariesHidden => 'All libraries are hidden';

	/// en: 'Hidden libraries (${count})'
	String hiddenLibrariesCount({required Object count}) => 'Hidden libraries (${count})';

	/// en: 'This library is empty'
	String get thisLibraryIsEmpty => 'This library is empty';

	/// en: 'All'
	String get all => 'All';

	/// en: 'Clear All'
	String get clearAll => 'Clear All';

	/// en: 'Are you sure you want to scan "${title}"?'
	String scanLibraryConfirm({required Object title}) => 'Are you sure you want to scan "${title}"?';

	/// en: 'Next scheduled scan: ${time}.'
	String nextScheduledScan({required Object time}) => 'Next scheduled scan: ${time}.';

	/// en: 'Are you sure you want to analyze "${title}"?'
	String analyzeLibraryConfirm({required Object title}) => 'Are you sure you want to analyze "${title}"?';

	/// en: 'Are you sure you want to refresh metadata for "${title}"?'
	String refreshMetadataConfirm({required Object title}) => 'Are you sure you want to refresh metadata for "${title}"?';

	/// en: 'Are you sure you want to empty trash for "${title}"?'
	String emptyTrashConfirm({required Object title}) => 'Are you sure you want to empty trash for "${title}"?';

	/// en: 'Manage Libraries'
	String get manageLibraries => 'Manage Libraries';

	/// en: 'Sort'
	String get sort => 'Sort';

	/// en: 'Sort By'
	String get sortBy => 'Sort By';

	/// en: 'Filter By'
	String get filterBy => 'Filter By';

	/// en: 'Filters'
	String get filters => 'Filters';

	/// en: 'Are you sure you want to perform this action?'
	String get confirmActionMessage => 'Are you sure you want to perform this action?';

	/// en: 'Show library'
	String get showLibrary => 'Show library';

	/// en: 'Hide library'
	String get hideLibrary => 'Hide library';

	/// en: 'Library options'
	String get libraryOptions => 'Library options';

	/// en: 'library content'
	String get content => 'library content';

	/// en: 'Select library'
	String get selectLibrary => 'Select library';

	/// en: 'Open in All Movies'
	String get openInAllMovies => 'Open in All Movies';

	/// en: 'Open in All Series'
	String get openInAllSeries => 'Open in All Series';

	/// en: 'with this source as filter'
	String get openInCatalogSubtitle => 'with this source as filter';

	/// en: 'Refresh All'
	String get refreshAllLibraries => 'Refresh All';

	/// en: 'Reorder'
	String get reorder => 'Reorder';

	/// en: 'Use the arrows to change the order. It applies to the source picker and to Home.'
	String get reorderIntro => 'Use the arrows to change the order. It applies to the source picker and to Home.';

	/// en: 'Filters (${count})'
	String filtersWithCount({required Object count}) => 'Filters (${count})';

	/// en: 'No recommendations available'
	String get noRecommendations => 'No recommendations available';

	/// en: 'No collections in this library'
	String get noCollections => 'No collections in this library';

	/// en: 'No folders found'
	String get noFoldersFound => 'No folders found';

	/// en: 'folders'
	String get folders => 'folders';

	late final TranslationsLibrariesTabsEn tabs = TranslationsLibrariesTabsEn.internal(_root);
	late final TranslationsLibrariesGroupingsEn groupings = TranslationsLibrariesGroupingsEn.internal(_root);
	late final TranslationsLibrariesFilterCategoriesEn filterCategories = TranslationsLibrariesFilterCategoriesEn.internal(_root);
	late final TranslationsLibrariesSortLabelsEn sortLabels = TranslationsLibrariesSortLabelsEn.internal(_root);
}

// Path: about
class TranslationsAboutEn {
	TranslationsAboutEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'About'
	String get title => 'About';

	/// en: 'Open Source Licenses'
	String get openSourceLicenses => 'Open Source Licenses';

	/// en: 'Version ${version}'
	String versionLabel({required Object version}) => 'Version ${version}';

	/// en: 'A beautiful Plex and Jellyfin client for Flutter'
	String get appDescription => 'A beautiful Plex and Jellyfin client for Flutter';

	/// en: 'View licenses of third-party libraries'
	String get viewLicensesDescription => 'View licenses of third-party libraries';

	/// en: 'Source code'
	String get sourceCode => 'Source code';

	/// en: 'Corresponding source for this build (GPL-3.0)'
	String get sourceCodeDescription => 'Corresponding source for this build (GPL-3.0)';

	/// en: 'Based on Plezy'
	String get basedOnPlezy => 'Based on Plezy';

	/// en: 'Upstream project'
	String get upstreamProject => 'Upstream project';

	/// en: 'Privacy policy'
	String get privacyPolicy => 'Privacy policy';

	/// en: 'Licence'
	String get licence => 'Licence';

	/// en: 'Sources'
	String get sources => 'Sources';

	/// en: 'TMDB: age rating, genres, cast, score, streaming services, trending and similar titles for Big P, and descriptions, genres, age ratings and artwork for titles on a Pleya Server.'
	String get tmdbSource => 'TMDB: age rating, genres, cast, score, streaming services, trending and similar titles for Big P, and descriptions, genres, age ratings and artwork for titles on a Pleya Server.';

	/// en: 'This product uses the TMDB API but is not endorsed or certified by TMDB.'
	String get tmdbAttribution => 'This product uses the TMDB API but is not endorsed or certified by TMDB.';

	/// en: 'Wikidata (CC0): age rating (MPA) of films for Big P.'
	String get wikidataSource => 'Wikidata (CC0): age rating (MPA) of films for Big P.';

	/// en: 'TVmaze (CC BY-SA): genres, runtime and score of series for Big P.'
	String get tvmazeSource => 'TVmaze (CC BY-SA): genres, runtime and score of series for Big P.';

	/// en: 'Trakt: age rating, genres, runtime and score for Big P.'
	String get traktSource => 'Trakt: age rating, genres, runtime and score for Big P.';
}

// Path: serverSelection
class TranslationsServerSelectionEn {
	TranslationsServerSelectionEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Couldn't connect to any servers. Check your network.'
	String get allServerConnectionsFailed => 'Couldn\'t connect to any servers. Check your network.';

	/// en: 'No servers found for ${username} (${email})'
	String noServersFoundForAccount({required Object username, required Object email}) => 'No servers found for ${username} (${email})';

	/// en: 'No media servers found'
	String get noServersFoundTitle => 'No media servers found';

	/// en: 'Your Plex account doesn't have access to any servers yet. Ask the server owner to share their library with you, or connect a Jellyfin server instead.'
	String get noServersFoundDescription => 'Your Plex account doesn\'t have access to any servers yet. Ask the server owner to share their library with you, or connect a Jellyfin server instead.';

	/// en: 'Connect a Jellyfin server'
	String get noServersFoundTryJellyfin => 'Connect a Jellyfin server';

	/// en: 'Try a different Plex account'
	String get noServersFoundRetryPlex => 'Try a different Plex account';

	/// en: 'Failed to load servers'
	String get failedToLoadServers => 'Failed to load servers';

	/// en: 'Something went wrong while loading your servers. Check your internet connection and try again.'
	String get failedToLoadServersDescription => 'Something went wrong while loading your servers. Check your internet connection and try again.';

	/// en: 'Can't reach the server'
	String get networkErrorTitle => 'Can\'t reach the server';

	/// en: 'Pleya couldn't connect to the internet. Check your network and try again.'
	String get networkErrorDescription => 'Pleya couldn\'t connect to the internet. Check your network and try again.';
}

// Path: hubDetail
class TranslationsHubDetailEn {
	TranslationsHubDetailEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Title'
	String get title => 'Title';

	/// en: 'Release Year'
	String get releaseYear => 'Release Year';

	/// en: 'Date Added'
	String get dateAdded => 'Date Added';

	/// en: 'Rating'
	String get rating => 'Rating';

	/// en: 'No items found'
	String get noItemsFound => 'No items found';
}

// Path: logs
class TranslationsLogsEn {
	TranslationsLogsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Clear Logs'
	String get clearLogs => 'Clear Logs';

	/// en: 'Copy Logs'
	String get copyLogs => 'Copy Logs';

	/// en: 'Upload Logs'
	String get uploadLogs => 'Upload Logs';

	/// en: 'Refresh'
	String get refreshLogs => 'Refresh';

	/// en: 'Level'
	String get levelFilter => 'Level';

	/// en: 'All'
	String get levelAll => 'All';

	/// en: 'Warnings'
	String get levelWarnings => 'Warnings';

	/// en: 'Errors'
	String get levelErrors => 'Errors';

	/// en: 'No lines at this level'
	String get noMatchingLogs => 'No lines at this level';

	/// en: '${shown} of ${total} lines'
	String lineCount({required Object shown, required Object total}) => '${shown} of ${total} lines';
}

// Path: licenses
class TranslationsLicensesEn {
	TranslationsLicensesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Related Packages'
	String get relatedPackages => 'Related Packages';

	/// en: 'License'
	String get license => 'License';

	/// en: 'License ${number}'
	String licenseNumber({required Object number}) => 'License ${number}';

	/// en: '${count} licenses'
	String licensesCount({required Object count}) => '${count} licenses';
}

// Path: navigation
class TranslationsNavigationEn {
	TranslationsNavigationEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Libraries'
	String get libraries => 'Libraries';

	/// en: 'Downloads'
	String get downloads => 'Downloads';

	/// en: 'Live TV'
	String get liveTv => 'Live TV';

	/// en: 'Watchlist'
	String get watchlist => 'Watchlist';

	/// en: 'My Pleya'
	String get myPleya => 'My Pleya';
}

// Path: watchlist
class TranslationsWatchlistEn {
	TranslationsWatchlistEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Watchlist'
	String get title => 'Watchlist';

	/// en: 'See all'
	String get seeAll => 'See all';

	/// en: 'Nothing on your watchlist yet'
	String get empty => 'Nothing on your watchlist yet';

	/// en: 'Titles you add from Plex or mark as a Jellyfin favorite show up here.'
	String get emptyBody => 'Titles you add from Plex or mark as a Jellyfin favorite show up here.';

	/// en: 'No titles match this filter'
	String get emptyFiltered => 'No titles match this filter';

	/// en: 'Try again'
	String get retry => 'Try again';

	/// en: 'Not available'
	String get notAvailable => 'Not available';

	/// en: 'Checking'
	String get checking => 'Checking';

	/// en: 'Not found on your connected media servers'
	String get notFoundOnServers => 'Not found on your connected media servers';

	/// en: 'Some of your media servers could not be reached. This title may already be there.'
	String get coverageIncomplete => 'Some of your media servers could not be reached. This title may already be there.';

	/// en: 'Remove from Watchlist'
	String get remove => 'Remove from Watchlist';

	/// en: 'Add to Watchlist'
	String get add => 'Add to Watchlist';

	/// en: 'Added to Watchlist'
	String get added => 'Added to Watchlist';

	/// en: 'Removed from Watchlist'
	String get removed => 'Removed from Watchlist';

	/// en: 'Could not update your watchlist'
	String get addFailed => 'Could not update your watchlist';

	/// en: 'Removed from some lists only. Your watchlist has been refreshed.'
	String get partiallyFailed => 'Removed from some lists only. Your watchlist has been refreshed.';

	/// en: 'You need a connection to change your watchlist'
	String get offlineRejected => 'You need a connection to change your watchlist';

	/// en: 'All'
	String get filterAll => 'All';

	/// en: 'Movies'
	String get filterMovies => 'Movies';

	/// en: 'Shows'
	String get filterShows => 'Shows';

	/// en: 'Available'
	String get filterAvailable => 'Available';

	/// en: 'Recently added'
	String get sortRecentlyAdded => 'Recently added';

	/// en: 'Title'
	String get sortTitle => 'Title';

	/// en: 'Year'
	String get sortYear => 'Year';

	/// en: 'Your watchlist has ${count} titles, but none of them match this filter.'
	String emptyFilteredBody({required Object count}) => 'Your watchlist has ${count} titles, but none of them match this filter.';

	/// en: 'One of your servers could not be reached, so this list may be incomplete.'
	String get coverageIncompleteList => 'One of your servers could not be reached, so this list may be incomplete.';

	late final TranslationsWatchlistRailEn rail = TranslationsWatchlistRailEn.internal(_root);
}

// Path: myPleya
class TranslationsMyPleyaEn {
	TranslationsMyPleyaEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'My Pleya'
	String get title => 'My Pleya';

	/// en: '(one) {1 download} (other) {{n} downloads}'
	String downloadsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 download',
		other: '{n} downloads',
	);

	/// en: 'See all'
	String get seeAll => 'See all';

	/// en: 'Movies, shows and sources'
	String get librariesSubtitle => 'Movies, shows and sources';

	/// en: 'Available offline'
	String get downloadsSubtitle => 'Available offline';

	/// en: 'Your requests and their status'
	String get requestsSubtitle => 'Your requests and their status';

	/// en: 'Ask, discover and find things faster.'
	String get bigPSubtitle => 'Ask, discover and find things faster.';

	/// en: '${count} online'
	String serversOnline({required Object count}) => '${count} online';

	/// en: 'Who is watching now?'
	String get activitySubtitle => 'Who is watching now?';

	/// en: 'Watch together'
	String get watchTogether => 'Watch together';

	/// en: 'Play in sync'
	String get watchTogetherSubtitle => 'Play in sync';

	/// en: 'Everything the way you like it'
	String get settingsSubtitle => 'Everything the way you like it';

	/// en: 'Version and information'
	String get aboutSubtitle => 'Version and information';

	/// en: 'Diagnostics and help'
	String get logsSubtitle => 'Diagnostics and help';

	/// en: '(one) {1 library} (other) {${n} libraries}'
	String librariesCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 library',
		other: '${n} libraries',
	);

	/// en: '(one) {1 collection} (other) {${n} collections}'
	String collectionsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 collection',
		other: '${n} collections',
	);

	/// en: '(one) {1 list} (other) {${n} lists}'
	String playlistsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 list',
		other: '${n} lists',
	);
}

// Path: liveTv
class TranslationsLiveTvEn {
	TranslationsLiveTvEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Live TV server is not available.'
	String get serverNotAvailable => 'Live TV server is not available.';

	/// en: 'Live TV server is not connected.'
	String get serverNotConnected => 'Live TV server is not connected.';

	/// en: 'Live TV'
	String get title => 'Live TV';

	/// en: 'Guide'
	String get guide => 'Guide';

	/// en: 'No channels available'
	String get noChannels => 'No channels available';

	/// en: 'No DVR configured on any server'
	String get noDvr => 'No DVR configured on any server';

	/// en: 'No program data available'
	String get noPrograms => 'No program data available';

	/// en: 'Live stream failed'
	String get liveStreamFailed => 'Live stream failed';

	/// en: 'Unknown Program'
	String get unknownProgram => 'Unknown Program';

	/// en: 'Unknown'
	String get unknownHub => 'Unknown';

	/// en: 'Unknown error'
	String get unknownError => 'Unknown error';

	/// en: 'Channel ${number}'
	String channelNumber({required Object number}) => 'Channel ${number}';

	/// en: 'Unknown channel'
	String get unknownChannel => 'Unknown channel';

	/// en: 'LIVE'
	String get live => 'LIVE';

	/// en: 'Reload Guide'
	String get reloadGuide => 'Reload Guide';

	/// en: 'Now'
	String get now => 'Now';

	/// en: 'Today'
	String get today => 'Today';

	/// en: 'Tomorrow'
	String get tomorrow => 'Tomorrow';

	/// en: 'Starts in ${minutes} min'
	String startsInMinutes({required Object minutes}) => 'Starts in ${minutes} min';

	/// en: '${day} at ${time}'
	String dayAtTime({required Object day, required Object time}) => '${day} at ${time}';

	/// en: 'Midnight'
	String get midnight => 'Midnight';

	/// en: 'Overnight'
	String get overnight => 'Overnight';

	/// en: 'Morning'
	String get morning => 'Morning';

	/// en: 'Daytime'
	String get daytime => 'Daytime';

	/// en: 'Evening'
	String get evening => 'Evening';

	/// en: 'Late Night'
	String get lateNight => 'Late Night';

	/// en: 'What's On'
	String get whatsOn => 'What\'s On';

	/// en: 'Watch Channel'
	String get watchChannel => 'Watch Channel';

	/// en: 'Favorites'
	String get favorites => 'Favorites';

	/// en: 'Reorder Favorites'
	String get reorderFavorites => 'Reorder Favorites';

	/// en: 'Could not save your favorite channels'
	String get favoritesSaveFailed => 'Could not save your favorite channels';

	/// en: 'Join Session in Progress'
	String get joinSession => 'Join Session in Progress';

	/// en: 'Watch from start (${minutes} min ago)'
	String watchFromStart({required Object minutes}) => 'Watch from start (${minutes} min ago)';

	/// en: 'Watch Live'
	String get watchLive => 'Watch Live';

	/// en: 'Go to Live'
	String get goToLive => 'Go to Live';

	/// en: 'Record'
	String get record => 'Record';

	/// en: 'Record Episode'
	String get recordEpisode => 'Record Episode';

	/// en: 'Record Series'
	String get recordSeries => 'Record Series';

	/// en: 'Record Options'
	String get recordOptions => 'Record Options';

	/// en: 'Recordings'
	String get recordings => 'Recordings';

	/// en: 'Scheduled'
	String get scheduledRecordings => 'Scheduled';

	/// en: 'Recording Rules'
	String get recordingRules => 'Recording Rules';

	/// en: 'Nothing scheduled to record'
	String get noScheduledRecordings => 'Nothing scheduled to record';

	/// en: 'No recording rules yet'
	String get noRecordingRules => 'No recording rules yet';

	/// en: 'Manage recording'
	String get manageRecording => 'Manage recording';

	/// en: 'Cancel recording'
	String get cancelRecording => 'Cancel recording';

	/// en: 'Cancel this recording?'
	String get cancelRecordingTitle => 'Cancel this recording?';

	/// en: '${title} will no longer be recorded.'
	String cancelRecordingMessage({required Object title}) => '${title} will no longer be recorded.';

	/// en: '${count} channels'
	String channelCount({required Object count}) => '${count} channels';

	/// en: 'Delete rule'
	String get deleteRule => 'Delete rule';

	/// en: 'one channel'
	String get oneChannel => 'one channel';

	/// en: 'Delete recording rule?'
	String get deleteRuleTitle => 'Delete recording rule?';

	/// en: 'Future episodes of ${title} will not be recorded.'
	String deleteRuleMessage({required Object title}) => 'Future episodes of ${title} will not be recorded.';

	/// en: 'Recording scheduled'
	String get recordingScheduled => 'Recording scheduled';

	/// en: 'This program is already scheduled'
	String get alreadyScheduled => 'This program is already scheduled';

	/// en: 'DVR settings require an admin account'
	String get dvrAdminRequired => 'DVR settings require an admin account';

	/// en: 'This is a borrowed connection: recordings can be viewed, not changed.'
	String get recordingsReadOnly => 'This is a borrowed connection: recordings can be viewed, not changed.';

	/// en: 'Couldn't schedule recording'
	String get recordingFailed => 'Couldn\'t schedule recording';

	/// en: 'Couldn't determine recording library'
	String get recordingTargetMissing => 'Couldn\'t determine recording library';

	/// en: 'Recording not available for this program'
	String get recordNotAvailable => 'Recording not available for this program';

	/// en: 'Recording cancelled'
	String get recordingCancelled => 'Recording cancelled';

	/// en: 'Recording rule deleted'
	String get recordingRuleDeleted => 'Recording rule deleted';

	/// en: 'Re-evaluate rules'
	String get processRecordingRules => 'Re-evaluate rules';

	/// en: 'Loading recordings...'
	String get loadingRecordings => 'Loading recordings...';

	/// en: 'Recording now'
	String get recordingInProgress => 'Recording now';

	/// en: '${count} scheduled'
	String recordingsCount({required Object count}) => '${count} scheduled';

	/// en: 'Edit rule'
	String get editRule => 'Edit rule';

	/// en: 'Edit'
	String get editRuleAction => 'Edit';

	/// en: 'Recording rule updated'
	String get recordingRuleUpdated => 'Recording rule updated';

	/// en: 'Guide refresh requested'
	String get guideReloadRequested => 'Guide refresh requested';

	/// en: 'Rule re-evaluation requested'
	String get rulesProcessRequested => 'Rule re-evaluation requested';

	/// en: 'Record show'
	String get recordShow => 'Record show';
}

// Path: collections
class TranslationsCollectionsEn {
	TranslationsCollectionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Collections'
	String get title => 'Collections';

	/// en: 'Collection'
	String get collection => 'Collection';

	/// en: 'Collection is empty'
	String get empty => 'Collection is empty';

	/// en: 'Add titles to this collection to see them here.'
	String get emptyBody => 'Add titles to this collection to see them here.';

	/// en: 'In this collection'
	String get inThisCollection => 'In this collection';

	/// en: 'Cannot delete: Unknown library section'
	String get unknownLibrarySection => 'Cannot delete: Unknown library section';

	/// en: 'Delete Collection'
	String get deleteCollection => 'Delete Collection';

	/// en: 'Delete "${title}"? This can't be undone.'
	String deleteConfirm({required Object title}) => 'Delete "${title}"? This can\'t be undone.';

	/// en: 'Collection deleted'
	String get deleted => 'Collection deleted';

	/// en: 'Failed to delete collection'
	String get deleteFailed => 'Failed to delete collection';

	/// en: 'Failed to delete collection'
	String get deleteFailedWithError => 'Failed to delete collection';

	/// en: 'Failed to load collection items'
	String get failedToLoadItems => 'Failed to load collection items';

	/// en: 'Select Collection'
	String get selectCollection => 'Select Collection';

	/// en: 'Collection Name'
	String get collectionName => 'Collection Name';

	/// en: 'Enter collection name'
	String get enterCollectionName => 'Enter collection name';

	/// en: 'Added to collection'
	String get addedToCollection => 'Added to collection';

	/// en: 'Failed to add to collection'
	String get errorAddingToCollection => 'Failed to add to collection';

	/// en: 'Collection created'
	String get created => 'Collection created';

	/// en: 'Remove from collection'
	String get removeFromCollection => 'Remove from collection';

	/// en: 'Remove "${title}" from this collection?'
	String removeFromCollectionConfirm({required Object title}) => 'Remove "${title}" from this collection?';

	/// en: 'Removed from collection'
	String get removedFromCollection => 'Removed from collection';

	/// en: 'Failed to remove from collection'
	String get removeFromCollectionFailed => 'Failed to remove from collection';

	/// en: 'Error removing from collection'
	String get removeFromCollectionError => 'Error removing from collection';

	/// en: 'Search collections...'
	String get searchCollections => 'Search collections...';
}

// Path: playlists
class TranslationsPlaylistsEn {
	TranslationsPlaylistsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Playlists'
	String get title => 'Playlists';

	/// en: 'Playlist'
	String get playlist => 'Playlist';

	/// en: 'No playlists found'
	String get noPlaylists => 'No playlists found';

	/// en: 'Create Playlist'
	String get create => 'Create Playlist';

	/// en: 'Playlist Name'
	String get playlistName => 'Playlist Name';

	/// en: 'Enter playlist name'
	String get enterPlaylistName => 'Enter playlist name';

	/// en: 'Delete Playlist'
	String get delete => 'Delete Playlist';

	/// en: 'Remove from Playlist'
	String get removeItem => 'Remove from Playlist';

	/// en: 'Smart Playlist'
	String get smartPlaylist => 'Smart Playlist';

	/// en: '${count} items'
	String itemCount({required Object count}) => '${count} items';

	/// en: '1 item'
	String get oneItem => '1 item';

	/// en: 'This playlist is empty'
	String get emptyPlaylist => 'This playlist is empty';

	/// en: 'Delete Playlist?'
	String get deleteConfirm => 'Delete Playlist?';

	/// en: 'Are you sure you want to delete "${name}"?'
	String deleteMessage({required Object name}) => 'Are you sure you want to delete "${name}"?';

	/// en: 'Playlist created'
	String get created => 'Playlist created';

	/// en: 'Playlist deleted'
	String get deleted => 'Playlist deleted';

	/// en: 'Added to playlist'
	String get itemAdded => 'Added to playlist';

	/// en: 'Removed from playlist'
	String get itemRemoved => 'Removed from playlist';

	/// en: 'Select Playlist'
	String get selectPlaylist => 'Select Playlist';

	/// en: 'Failed to create playlist'
	String get errorCreating => 'Failed to create playlist';

	/// en: 'Failed to delete playlist'
	String get errorDeleting => 'Failed to delete playlist';

	/// en: 'Failed to load playlists'
	String get errorLoading => 'Failed to load playlists';

	/// en: 'Failed to add to playlist'
	String get errorAdding => 'Failed to add to playlist';

	/// en: 'Failed to reorder playlist item'
	String get errorReordering => 'Failed to reorder playlist item';

	/// en: 'This playlist changed elsewhere. It has been reloaded, so make your move again.'
	String get changedElsewhere => 'This playlist changed elsewhere. It has been reloaded, so make your move again.';

	/// en: 'Failed to remove from playlist'
	String get errorRemoving => 'Failed to remove from playlist';
}

// Path: watchTogether
class TranslationsWatchTogetherEn {
	TranslationsWatchTogetherEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Watch Together'
	String get title => 'Watch Together';

	/// en: 'Watch content in sync with friends and family'
	String get description => 'Watch content in sync with friends and family';

	/// en: 'Create Session'
	String get createSession => 'Create Session';

	/// en: 'Creating...'
	String get creating => 'Creating...';

	/// en: 'Join Session'
	String get joinSession => 'Join Session';

	/// en: 'Joining...'
	String get joining => 'Joining...';

	/// en: 'Control Mode'
	String get controlMode => 'Control Mode';

	/// en: 'Who can control playback?'
	String get controlModeQuestion => 'Who can control playback?';

	/// en: 'Host Only'
	String get hostOnly => 'Host Only';

	/// en: 'Anyone'
	String get anyone => 'Anyone';

	/// en: 'Hosting Session'
	String get hostingSession => 'Hosting Session';

	/// en: 'In Session'
	String get inSession => 'In Session';

	/// en: 'Session Code'
	String get sessionCode => 'Session Code';

	/// en: 'Host controls playback'
	String get hostControlsPlayback => 'Host controls playback';

	/// en: 'Anyone can control playback'
	String get anyoneCanControl => 'Anyone can control playback';

	/// en: 'Host controls'
	String get hostControls => 'Host controls';

	/// en: 'Anyone controls'
	String get anyoneControls => 'Anyone controls';

	/// en: 'Participants'
	String get participants => 'Participants';

	/// en: 'Host'
	String get host => 'Host';

	/// en: 'HOST'
	String get hostBadge => 'HOST';

	/// en: 'You are the host'
	String get youAreHost => 'You are the host';

	/// en: 'Watching with others'
	String get watchingWithOthers => 'Watching with others';

	/// en: 'End Session'
	String get endSession => 'End Session';

	/// en: 'Leave Session'
	String get leaveSession => 'Leave Session';

	/// en: 'End Session?'
	String get endSessionQuestion => 'End Session?';

	/// en: 'Leave Session?'
	String get leaveSessionQuestion => 'Leave Session?';

	/// en: 'This will end the session for all participants.'
	String get endSessionConfirm => 'This will end the session for all participants.';

	/// en: 'You will be removed from the session.'
	String get leaveSessionConfirm => 'You will be removed from the session.';

	/// en: 'This will end the watch session for all participants.'
	String get endSessionConfirmOverlay => 'This will end the watch session for all participants.';

	/// en: 'You will be disconnected from the watch session.'
	String get leaveSessionConfirmOverlay => 'You will be disconnected from the watch session.';

	/// en: 'End'
	String get end => 'End';

	/// en: 'Leave'
	String get leave => 'Leave';

	/// en: 'Syncing...'
	String get syncing => 'Syncing...';

	/// en: 'Join Watch Session'
	String get joinWatchSession => 'Join Watch Session';

	/// en: 'Enter 5-character code'
	String get enterCodeHint => 'Enter 5-character code';

	/// en: 'Paste from clipboard'
	String get pasteFromClipboard => 'Paste from clipboard';

	/// en: 'Please enter a session code'
	String get pleaseEnterCode => 'Please enter a session code';

	/// en: 'Session code must be 5 characters'
	String get codeMustBe5Chars => 'Session code must be 5 characters';

	/// en: 'Enter the host's session code to join.'
	String get joinInstructions => 'Enter the host\'s session code to join.';

	/// en: 'Failed to create session'
	String get failedToCreate => 'Failed to create session';

	/// en: 'Failed to join session'
	String get failedToJoin => 'Failed to join session';

	/// en: 'Session code copied to clipboard'
	String get sessionCodeCopied => 'Session code copied to clipboard';

	/// en: 'Relay server unreachable. ISP blocking may prevent Watch Together.'
	String get relayUnreachable => 'Relay server unreachable. ISP blocking may prevent Watch Together.';

	/// en: 'Reconnecting to host...'
	String get reconnectingToHost => 'Reconnecting to host...';

	/// en: 'Current Playback'
	String get currentPlayback => 'Current Playback';

	/// en: 'Join Current Playback'
	String get joinCurrentPlayback => 'Join Current Playback';

	/// en: 'Jump back into what the host is currently watching'
	String get joinCurrentPlaybackDescription => 'Jump back into what the host is currently watching';

	/// en: 'Failed to open current playback'
	String get failedToOpenCurrentPlayback => 'Failed to open current playback';

	/// en: '${name} joined'
	String participantJoined({required Object name}) => '${name} joined';

	/// en: '${name} left'
	String participantLeft({required Object name}) => '${name} left';

	/// en: '${name} paused'
	String participantPaused({required Object name}) => '${name} paused';

	/// en: '${name} resumed'
	String participantResumed({required Object name}) => '${name} resumed';

	/// en: '${name} seeked'
	String participantSeeked({required Object name}) => '${name} seeked';

	/// en: '${name} is buffering'
	String participantBuffering({required Object name}) => '${name} is buffering';

	/// en: '${name} is on an older app version — sync unavailable'
	String participantNeedsUpdate({required Object name}) => '${name} is on an older app version — sync unavailable';

	/// en: 'Resuming without ${name}'
	String resumingWithout({required Object name}) => 'Resuming without ${name}';

	/// en: 'Waiting for others to load...'
	String get waitingForParticipants => 'Waiting for others to load...';

	/// en: 'Waiting for ${name}...'
	String waitingForName({required Object name}) => 'Waiting for ${name}...';

	/// en: 'Recent Rooms'
	String get recentRooms => 'Recent Rooms';

	/// en: 'Rename Room'
	String get renameRoom => 'Rename Room';

	/// en: 'Remove'
	String get removeRoom => 'Remove';

	/// en: 'Couldn't switch — server unavailable for sync'
	String get guestSwitchUnavailable => 'Couldn\'t switch — server unavailable for sync';

	/// en: 'Couldn't switch — content not found on this server'
	String get guestSwitchFailed => 'Couldn\'t switch — content not found on this server';

	/// en: 'Invite others with a code'
	String get createSessionHint => 'Invite others with a code';

	/// en: 'Enter your host's code'
	String get joinSessionHint => 'Enter your host\'s code';

	/// en: 'No sessions yet'
	String get noRecentRooms => 'No sessions yet';

	/// en: 'A session you create or join appears here'
	String get noRecentRoomsHint => 'A session you create or join appears here';
}

// Path: downloads
class TranslationsDownloadsEn {
	TranslationsDownloadsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Downloads'
	String get title => 'Downloads';

	/// en: 'Download'
	String get downloadAction => 'Download';

	/// en: 'Manage'
	String get manage => 'Manage';

	/// en: 'TV Shows'
	String get tvShows => 'TV Shows';

	/// en: 'Movies'
	String get movies => 'Movies';

	/// en: 'No downloads yet'
	String get noDownloads => 'No downloads yet';

	/// en: 'Downloaded content will appear here for offline viewing'
	String get noDownloadsDescription => 'Downloaded content will appear here for offline viewing';

	/// en: 'Download'
	String get downloadNow => 'Download';

	/// en: 'Delete download'
	String get deleteDownload => 'Delete download';

	/// en: 'Retry download'
	String get retryDownload => 'Retry download';

	/// en: 'Download queued'
	String get downloadQueued => 'Download queued';

	/// en: 'Waiting for network'
	String get waitingForNetwork => 'Waiting for network';

	/// en: 'Download resumed'
	String get downloadResumed => 'Download resumed';

	/// en: 'Server error: file may exceed the remote bitrate limit'
	String get serverErrorBitrate => 'Server error: file may exceed the remote bitrate limit';

	/// en: 'Not enough storage space on this device'
	String get storageFull => 'Not enough storage space on this device';

	/// en: '${count} episodes queued for download'
	String episodesQueued({required Object count}) => '${count} episodes queued for download';

	/// en: 'Download deleted'
	String get downloadDeleted => 'Download deleted';

	/// en: 'Delete "${title}" from this device?'
	String deleteConfirm({required Object title}) => 'Delete "${title}" from this device?';

	/// en: 'Cancelled Download'
	String get cancelledDownloadTitle => 'Cancelled Download';

	/// en: 'This download was cancelled. What would you like to do?'
	String get cancelledDownloadMessage => 'This download was cancelled. What would you like to do?';

	/// en: 'All episodes already downloaded'
	String get allEpisodesAlreadyDownloaded => 'All episodes already downloaded';

	/// en: 'Resume download'
	String get resumeDownload => 'Resume download';

	/// en: 'Cancelled download'
	String get cancelledDownload => 'Cancelled download';

	/// en: '${file} (syncing ${status})'
	String syncingFile({required Object file, required Object status}) => '${file} (syncing ${status})';

	/// en: 'Downloaded ${file} - Click to complete'
	String downloadedFileClickToComplete({required Object file}) => 'Downloaded ${file} - Click to complete';

	/// en: 'Partially downloaded - Click to complete'
	String get partialDownloadClickToComplete => 'Partially downloaded - Click to complete';

	/// en: 'Deleting...'
	String get deleting => 'Deleting...';

	/// en: 'Deleting ${title}... (${current} of ${total})'
	String deletingWithProgress({required Object title, required Object current, required Object total}) => 'Deleting ${title}... (${current} of ${total})';

	/// en: 'Queued'
	String get queuedTooltip => 'Queued';

	/// en: 'Queued ${files}'
	String queuedFilesTooltip({required Object files}) => 'Queued ${files}';

	/// en: 'Downloading...'
	String get downloadingTooltip => 'Downloading...';

	/// en: 'Downloading ${files}'
	String downloadingFilesTooltip({required Object files}) => 'Downloading ${files}';

	/// en: 'No downloads'
	String get noDownloadsTree => 'No downloads';

	/// en: 'Pause all'
	String get pauseAll => 'Pause all';

	/// en: 'Resume all'
	String get resumeAll => 'Resume all';

	/// en: 'Delete all'
	String get deleteAll => 'Delete all';

	/// en: 'Select Version'
	String get selectVersion => 'Select Version';

	/// en: 'All episodes'
	String get allEpisodes => 'All episodes';

	/// en: 'Unwatched only'
	String get unwatchedOnly => 'Unwatched only';

	/// en: 'Next ${count} unwatched'
	String nextNUnwatched({required Object count}) => 'Next ${count} unwatched';

	/// en: 'Custom amount...'
	String get customAmount => 'Custom amount...';

	/// en: 'Include Specials'
	String get includeSpecials => 'Include Specials';

	/// en: 'How many episodes?'
	String get howManyEpisodes => 'How many episodes?';

	/// en: '${count} items queued for download'
	String itemsQueued({required Object count}) => '${count} items queued for download';

	/// en: 'Keep synced'
	String get keepSynced => 'Keep synced';

	/// en: 'Download once'
	String get downloadOnce => 'Download once';

	/// en: 'Keep ${count} unwatched'
	String keepNUnwatched({required Object count}) => 'Keep ${count} unwatched';

	/// en: 'Edit sync rule'
	String get editSyncRule => 'Edit sync rule';

	/// en: 'Remove sync rule'
	String get removeSyncRule => 'Remove sync rule';

	/// en: 'Stop syncing "${title}"? Downloaded episodes will be kept.'
	String removeSyncRuleConfirm({required Object title}) => 'Stop syncing "${title}"? Downloaded episodes will be kept.';

	/// en: 'Sync rule created — keeping ${count} unwatched episodes'
	String syncRuleCreated({required Object count}) => 'Sync rule created — keeping ${count} unwatched episodes';

	/// en: 'Sync rule updated'
	String get syncRuleUpdated => 'Sync rule updated';

	/// en: 'Sync rule removed'
	String get syncRuleRemoved => 'Sync rule removed';

	/// en: 'Synced ${count} new episodes for ${title}'
	String syncedNewEpisodes({required Object count, required Object title}) => 'Synced ${count} new episodes for ${title}';

	/// en: 'Synced ${count} new episodes across ${shows} shows'
	String syncedNewEpisodesAcrossShows({required Object count, required Object shows}) => 'Synced ${count} new episodes across ${shows} shows';

	/// en: 'Sync rules'
	String get activeSyncRules => 'Sync rules';

	/// en: 'No sync rules'
	String get noSyncRules => 'No sync rules';

	/// en: 'Manage sync'
	String get manageSyncRule => 'Manage sync';

	/// en: 'Episode count'
	String get editEpisodeCount => 'Episode count';

	/// en: 'Sync filter'
	String get editSyncFilter => 'Sync filter';

	/// en: 'Syncing all items'
	String get syncAllItems => 'Syncing all items';

	/// en: 'Syncing unwatched items'
	String get syncUnwatchedItems => 'Syncing unwatched items';

	/// en: 'Server: ${server} • ${status}'
	String syncRuleServerContext({required Object server, required Object status}) => 'Server: ${server} • ${status}';

	/// en: 'Available'
	String get syncRuleAvailable => 'Available';

	/// en: 'Offline'
	String get syncRuleOffline => 'Offline';

	/// en: 'Sign in required'
	String get syncRuleSignInRequired => 'Sign in required';

	/// en: 'Not available for current profile'
	String get syncRuleNotAvailableForProfile => 'Not available for current profile';

	/// en: 'Unknown server'
	String get syncRuleUnknownServer => 'Unknown server';

	/// en: 'Sync rule created'
	String get syncRuleListCreated => 'Sync rule created';
}

// Path: shaders
class TranslationsShadersEn {
	TranslationsShadersEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Shaders'
	String get title => 'Shaders';

	/// en: 'No video enhancement'
	String get noShaderDescription => 'No video enhancement';

	/// en: 'NVIDIA image scaling for sharper video'
	String get nvscalerDescription => 'NVIDIA image scaling for sharper video';

	/// en: 'Neutral'
	String get artcnnVariantNeutral => 'Neutral';

	/// en: 'Denoise'
	String get artcnnVariantDenoise => 'Denoise';

	/// en: 'Denoise + Sharpen'
	String get artcnnVariantDenoiseSharpen => 'Denoise + Sharpen';

	/// en: 'Fast'
	String get qualityFast => 'Fast';

	/// en: 'High Quality'
	String get qualityHQ => 'High Quality';

	/// en: 'Mode'
	String get mode => 'Mode';

	/// en: 'Import Shader'
	String get importShader => 'Import Shader';

	/// en: 'Custom GLSL shader'
	String get customShaderDescription => 'Custom GLSL shader';

	/// en: 'Shader imported'
	String get shaderImported => 'Shader imported';

	/// en: 'Failed to import shader'
	String get shaderImportFailed => 'Failed to import shader';

	/// en: 'Delete Shader'
	String get deleteShader => 'Delete Shader';

	/// en: 'Delete "${name}"?'
	String deleteShaderConfirm({required Object name}) => 'Delete "${name}"?';
}

// Path: companionRemote
class TranslationsCompanionRemoteEn {
	TranslationsCompanionRemoteEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Companion Remote'
	String get title => 'Companion Remote';

	/// en: 'Control a TV or computer'
	String get myPleyaSubtitle => 'Control a TV or computer';

	/// en: 'Connected to ${name}'
	String connectedTo({required Object name}) => 'Connected to ${name}';

	/// en: 'Unknown Device'
	String get unknownDevice => 'Unknown Device';

	late final TranslationsCompanionRemoteSessionEn session = TranslationsCompanionRemoteSessionEn.internal(_root);
	late final TranslationsCompanionRemotePairingEn pairing = TranslationsCompanionRemotePairingEn.internal(_root);
	late final TranslationsCompanionRemoteRemoteEn remote = TranslationsCompanionRemoteRemoteEn.internal(_root);
	late final TranslationsCompanionRemoteErrorsEn errors = TranslationsCompanionRemoteErrorsEn.internal(_root);
}

// Path: videoSettings
class TranslationsVideoSettingsEn {
	TranslationsVideoSettingsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Playback Speed'
	String get playbackSpeed => 'Playback Speed';

	/// en: 'Zoom'
	String get zoom => 'Zoom';

	/// en: 'Sleep Timer'
	String get sleepTimer => 'Sleep Timer';

	/// en: 'Audio Delay'
	String get audioSync => 'Audio Delay';

	/// en: 'Subtitle Delay'
	String get subtitleSync => 'Subtitle Delay';

	/// en: 'HDR'
	String get hdr => 'HDR';

	/// en: 'Audio Output'
	String get audioOutput => 'Audio Output';

	/// en: 'Performance Overlay'
	String get performanceOverlay => 'Performance Overlay';

	/// en: 'Audio Passthrough'
	String get audioPassthrough => 'Audio Passthrough';

	/// en: 'Audio Output Mode'
	String get audioOutputTitle => 'Audio Output Mode';

	late final TranslationsVideoSettingsAudioOutputModesEn audioOutputModes = TranslationsVideoSettingsAudioOutputModesEn.internal(_root);
	late final TranslationsVideoSettingsAudioOutputDecisionsEn audioOutputDecisions = TranslationsVideoSettingsAudioOutputDecisionsEn.internal(_root);
	late final TranslationsVideoSettingsAudioOutputModeDescriptionsEn audioOutputModeDescriptions = TranslationsVideoSettingsAudioOutputModeDescriptionsEn.internal(_root);
	late final TranslationsVideoSettingsAudioOutputRenderingEn audioOutputRendering = TranslationsVideoSettingsAudioOutputRenderingEn.internal(_root);

	/// en: 'now: ${mode}'
	String audioOutputNow({required Object mode}) => 'now: ${mode}';

	/// en: 'Normalize Loudness'
	String get audioNormalization => 'Normalize Loudness';

	/// en: 'Dolby passthrough is running, so audio processing is off. Your receiver sets the level.'
	String get audioNormalizationSuspended => 'Dolby passthrough is running, so audio processing is off. Your receiver sets the level.';

	/// en: 'Priority'
	String get audioPriorityTitle => 'Priority';

	late final TranslationsVideoSettingsAudioPrioritiesEn audioPriorities = TranslationsVideoSettingsAudioPrioritiesEn.internal(_root);

	/// en: 'Even out volume'
	String get audioLevelVolume => 'Even out volume';

	/// en: 'Brings every title to the same level as the rest of your TV'
	String get audioLevelVolumeDescription => 'Brings every title to the same level as the rest of your TV';

	/// en: 'Reduce loud sounds'
	String get audioReduceLoudSounds => 'Reduce loud sounds';

	/// en: 'Narrows the gap between dialogue and loud effects'
	String get audioReduceLoudSoundsDescription => 'Narrows the gap between dialogue and loud effects';

	/// en: 'Try lower quality'
	String get tryLowerQuality => 'Try lower quality';

	/// en: 'This output can't take a Dolby bitstream — switched to decoded audio.'
	String get audioPassthroughUnavailable => 'This output can\'t take a Dolby bitstream — switched to decoded audio.';
}

// Path: performanceOverlay
class TranslationsPerformanceOverlayEn {
	TranslationsPerformanceOverlayEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Color'
	String get color => 'Color';

	/// en: 'Performance'
	String get performance => 'Performance';

	/// en: 'Buffer'
	String get buffer => 'Buffer';

	/// en: 'App'
	String get app => 'App';

	/// en: 'Decoder'
	String get decoder => 'Decoder';

	/// en: 'Raw Decoder'
	String get rawDecoder => 'Raw Decoder';

	/// en: 'Tunneling'
	String get tunneling => 'Tunneling';

	/// en: 'Aspect'
	String get aspect => 'Aspect';

	/// en: 'Rotation'
	String get rotation => 'Rotation';

	/// en: 'DV Source'
	String get dvSource => 'DV Source';

	/// en: 'DV Path'
	String get dvPath => 'DV Path';

	/// en: 'P7 Conv'
	String get p7Conversion => 'P7 Conv';

	/// en: 'Sample Rate'
	String get sampleRate => 'Sample Rate';

	/// en: 'Audio Driver'
	String get audioDriver => 'Audio Driver';

	/// en: 'Out Format'
	String get audioOutFormat => 'Out Format';

	/// en: 'Requested'
	String get audioRequested => 'Requested';

	/// en: 'Actual'
	String get audioActual => 'Actual';

	/// en: 'measuring…'
	String get audioMeasuring => 'measuring…';

	/// en: 'bitstream'
	String get audioBitstream => 'bitstream';

	/// en: 'fell back'
	String get audioFellBack => 'fell back';

	/// en: 'Filters'
	String get audioFilters => 'Filters';

	/// en: 'none'
	String get audioFiltersNone => 'none';

	/// en: 'Volume'
	String get volume => 'Volume';

	/// en: 'Pixel Fmt'
	String get pixelFormat => 'Pixel Fmt';

	/// en: 'HW Fmt'
	String get hwFormat => 'HW Fmt';

	/// en: 'Matrix'
	String get matrix => 'Matrix';

	/// en: 'Primaries'
	String get primaries => 'Primaries';

	/// en: 'Transfer'
	String get transfer => 'Transfer';

	/// en: 'Render FPS'
	String get renderFps => 'Render FPS';

	/// en: 'Display FPS'
	String get displayFps => 'Display FPS';

	/// en: 'A/V Sync'
	String get avSync => 'A/V Sync';

	/// en: 'Dropped'
	String get dropped => 'Dropped';

	/// en: 'DV RPUs'
	String get dvRpus => 'DV RPUs';

	/// en: 'DV RPU Avg'
	String get dvRpuAverage => 'DV RPU Avg';

	/// en: 'DV Sample Avg'
	String get dvSampleAverage => 'DV Sample Avg';

	/// en: 'Max Luma'
	String get maxLuma => 'Max Luma';

	/// en: 'Min Luma'
	String get minLuma => 'Min Luma';

	/// en: 'MaxCLL'
	String get maxCll => 'MaxCLL';

	/// en: 'MaxFALL'
	String get maxFall => 'MaxFALL';

	/// en: 'Cache Used'
	String get cacheUsed => 'Cache Used';

	/// en: 'Cache Limit'
	String get cacheLimit => 'Cache Limit';

	/// en: 'Speed'
	String get speed => 'Speed';

	/// en: 'Player'
	String get player => 'Player';

	/// en: 'Memory'
	String get memory => 'Memory';

	/// en: 'UI FPS'
	String get uiFps => 'UI FPS';
}

// Path: externalPlayer
class TranslationsExternalPlayerEn {
	TranslationsExternalPlayerEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'External Player'
	String get title => 'External Player';

	/// en: 'Use External Player'
	String get useExternalPlayer => 'Use External Player';

	/// en: 'Open videos in another app'
	String get useExternalPlayerDescription => 'Open videos in another app';

	/// en: 'Select Player'
	String get selectPlayer => 'Select Player';

	/// en: 'Custom Players'
	String get customPlayers => 'Custom Players';

	/// en: 'System Default'
	String get systemDefault => 'System Default';

	/// en: 'Add Custom Player'
	String get addCustomPlayer => 'Add Custom Player';

	/// en: 'Player Name'
	String get playerName => 'Player Name';

	/// en: 'My Player'
	String get playerNameHint => 'My Player';

	/// en: 'Command'
	String get playerCommand => 'Command';

	/// en: 'Package Name'
	String get playerPackage => 'Package Name';

	/// en: 'URL Scheme'
	String get playerUrlScheme => 'URL Scheme';

	/// en: 'Off'
	String get off => 'Off';

	/// en: 'Failed to open external player'
	String get launchFailed => 'Failed to open external player';

	/// en: '${name} is not installed'
	String appNotInstalled({required Object name}) => '${name} is not installed';

	/// en: 'Play in External Player'
	String get playInExternalPlayer => 'Play in External Player';
}

// Path: metadataEdit
class TranslationsMetadataEditEn {
	TranslationsMetadataEditEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Edit...'
	String get editMetadata => 'Edit...';

	/// en: 'Edit Metadata'
	String get screenTitle => 'Edit Metadata';

	/// en: 'Basic Info'
	String get basicInfo => 'Basic Info';

	/// en: 'Artwork'
	String get artwork => 'Artwork';

	/// en: 'Advanced Settings'
	String get advancedSettings => 'Advanced Settings';

	/// en: 'Title'
	String get title => 'Title';

	/// en: 'Sort Title'
	String get sortTitle => 'Sort Title';

	/// en: 'Original Title'
	String get originalTitle => 'Original Title';

	/// en: 'Release Date'
	String get releaseDate => 'Release Date';

	/// en: 'Content Rating'
	String get contentRating => 'Content Rating';

	/// en: 'Studio'
	String get studio => 'Studio';

	/// en: 'Tagline'
	String get tagline => 'Tagline';

	/// en: 'Summary'
	String get summary => 'Summary';

	/// en: 'Poster'
	String get poster => 'Poster';

	/// en: 'Background'
	String get background => 'Background';

	/// en: 'Logo'
	String get logo => 'Logo';

	/// en: 'Square Art'
	String get squareArt => 'Square Art';

	/// en: 'Select Poster'
	String get selectPoster => 'Select Poster';

	/// en: 'Select Background'
	String get selectBackground => 'Select Background';

	/// en: 'Select Logo'
	String get selectLogo => 'Select Logo';

	/// en: 'Select Square Art'
	String get selectSquareArt => 'Select Square Art';

	/// en: 'From URL'
	String get fromUrl => 'From URL';

	/// en: 'Upload File'
	String get uploadFile => 'Upload File';

	/// en: 'Enter image URL'
	String get enterImageUrl => 'Enter image URL';

	/// en: 'Image URL'
	String get imageUrl => 'Image URL';

	/// en: 'Metadata updated'
	String get metadataUpdated => 'Metadata updated';

	/// en: 'Failed to update metadata'
	String get metadataUpdateFailed => 'Failed to update metadata';

	/// en: 'Artwork updated'
	String get artworkUpdated => 'Artwork updated';

	/// en: 'Failed to update artwork'
	String get artworkUpdateFailed => 'Failed to update artwork';

	/// en: 'No artwork available'
	String get noArtworkAvailable => 'No artwork available';

	/// en: 'Not set'
	String get notSet => 'Not set';

	/// en: 'Library default'
	String get libraryDefault => 'Library default';

	/// en: 'Account default'
	String get accountDefault => 'Account default';

	/// en: 'Series default'
	String get seriesDefault => 'Series default';

	/// en: 'Episode Sorting'
	String get episodeSorting => 'Episode Sorting';

	/// en: 'Oldest first'
	String get oldestFirst => 'Oldest first';

	/// en: 'Newest first'
	String get newestFirst => 'Newest first';

	/// en: 'Keep'
	String get keep => 'Keep';

	/// en: 'All episodes'
	String get allEpisodes => 'All episodes';

	/// en: '${count} latest episodes'
	String latestEpisodes({required Object count}) => '${count} latest episodes';

	/// en: 'Latest episode'
	String get latestEpisode => 'Latest episode';

	/// en: 'Episodes added in the past ${count} days'
	String episodesAddedPastDays({required Object count}) => 'Episodes added in the past ${count} days';

	/// en: 'Delete Episodes After Playing'
	String get deleteAfterPlaying => 'Delete Episodes After Playing';

	/// en: 'Never'
	String get never => 'Never';

	/// en: 'After a day'
	String get afterADay => 'After a day';

	/// en: 'After a week'
	String get afterAWeek => 'After a week';

	/// en: 'After a month'
	String get afterAMonth => 'After a month';

	/// en: 'On next refresh'
	String get onNextRefresh => 'On next refresh';

	/// en: 'Seasons'
	String get seasons => 'Seasons';

	/// en: 'Show'
	String get show => 'Show';

	/// en: 'Hide'
	String get hide => 'Hide';

	/// en: 'Episode Ordering'
	String get episodeOrdering => 'Episode Ordering';

	/// en: 'The Movie Database (Aired)'
	String get tmdbAiring => 'The Movie Database (Aired)';

	/// en: 'TheTVDB (Aired)'
	String get tvdbAiring => 'TheTVDB (Aired)';

	/// en: 'TheTVDB (Absolute)'
	String get tvdbAbsolute => 'TheTVDB (Absolute)';

	/// en: 'Metadata Language'
	String get metadataLanguage => 'Metadata Language';

	/// en: 'Use Original Title'
	String get useOriginalTitle => 'Use Original Title';

	/// en: 'Preferred Audio Language'
	String get preferredAudioLanguage => 'Preferred Audio Language';

	/// en: 'Preferred Subtitle Language'
	String get preferredSubtitleLanguage => 'Preferred Subtitle Language';

	/// en: 'Auto-Select Subtitle Mode'
	String get subtitleMode => 'Auto-Select Subtitle Mode';

	/// en: 'Manually selected'
	String get manuallySelected => 'Manually selected';

	/// en: 'Shown with foreign audio'
	String get shownWithForeignAudio => 'Shown with foreign audio';

	/// en: 'Always enabled'
	String get alwaysEnabled => 'Always enabled';

	/// en: 'Tags'
	String get tags => 'Tags';

	/// en: 'Add tag'
	String get addTag => 'Add tag';

	/// en: 'Genre'
	String get genre => 'Genre';

	/// en: 'Director'
	String get director => 'Director';

	/// en: 'Writer'
	String get writer => 'Writer';

	/// en: 'Producer'
	String get producer => 'Producer';

	/// en: 'Country'
	String get country => 'Country';

	/// en: 'Collection'
	String get collection => 'Collection';

	/// en: 'Label'
	String get label => 'Label';

	/// en: 'Style'
	String get style => 'Style';

	/// en: 'Mood'
	String get mood => 'Mood';
}

// Path: matchScreen
class TranslationsMatchScreenEn {
	TranslationsMatchScreenEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Match...'
	String get match => 'Match...';

	/// en: 'Fix Match...'
	String get fixMatch => 'Fix Match...';

	/// en: 'Unmatch'
	String get unmatch => 'Unmatch';

	/// en: 'Clear this match? Plex treats it as unmatched until rematched.'
	String get unmatchConfirm => 'Clear this match? Plex treats it as unmatched until rematched.';

	/// en: 'Item unmatched'
	String get unmatchSuccess => 'Item unmatched';

	/// en: 'Failed to unmatch item'
	String get unmatchFailed => 'Failed to unmatch item';

	/// en: 'Match applied'
	String get matchApplied => 'Match applied';

	/// en: 'Failed to apply match'
	String get matchFailed => 'Failed to apply match';

	/// en: 'Title'
	String get titleHint => 'Title';

	/// en: 'Year'
	String get yearHint => 'Year';

	/// en: 'Search'
	String get search => 'Search';

	/// en: 'No matches found'
	String get noMatchesFound => 'No matches found';
}

// Path: serverTasks
class TranslationsServerTasksEn {
	TranslationsServerTasksEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Server Tasks'
	String get title => 'Server Tasks';

	/// en: 'Failed to load tasks'
	String get failedToLoad => 'Failed to load tasks';

	/// en: 'No tasks running'
	String get noTasks => 'No tasks running';
}

// Path: seerr
class TranslationsSeerrEn {
	TranslationsSeerrEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Requests'
	String get title => 'Requests';

	/// en: 'Request movies and shows from your Jellyseerr or Overseerr server.'
	String get hubSubtitle => 'Request movies and shows from your Jellyseerr or Overseerr server.';

	/// en: 'Not configured'
	String get notConfigured => 'Not configured';

	/// en: 'Server URL'
	String get serverUrl => 'Server URL';

	/// en: 'https://requests.example.com'
	String get serverUrlHint => 'https://requests.example.com';

	/// en: 'Sign-in method'
	String get authMode => 'Sign-in method';

	/// en: 'Sign in with Plex'
	String get authPlex => 'Sign in with Plex';

	/// en: 'One-tap using your existing Plex login.'
	String get authPlexSubtitle => 'One-tap using your existing Plex login.';

	/// en: 'Email and password'
	String get authLocal => 'Email and password';

	/// en: 'API key'
	String get authApiKey => 'API key';

	/// en: 'Email'
	String get email => 'Email';

	/// en: 'Password'
	String get password => 'Password';

	/// en: 'API key'
	String get apiKey => 'API key';

	/// en: 'From Settings → General on your server'
	String get apiKeyHint => 'From Settings → General on your server';

	/// en: 'API-key mode files requests as the admin user. Sign in with Plex for per-user attribution.'
	String get adminAttributionNote => 'API-key mode files requests as the admin user. Sign in with Plex for per-user attribution.';

	/// en: 'Tip: this is easier to set up on your phone or computer.'
	String get setupOnDesktopNote => 'Tip: this is easier to set up on your phone or computer.';

	/// en: 'Test connection'
	String get testConnection => 'Test connection';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Disconnect'
	String get disconnect => 'Disconnect';

	/// en: 'Disconnect requests server?'
	String get disconnectConfirm => 'Disconnect requests server?';

	/// en: 'Pleya will stop sending requests. You can reconnect any time.'
	String get disconnectConfirmBody => 'Pleya will stop sending requests. You can reconnect any time.';

	/// en: 'Signed in as ${name}'
	String connectedAs({required Object name}) => 'Signed in as ${name}';

	/// en: 'Server version ${version}'
	String serverVersion({required Object version}) => 'Server version ${version}';

	/// en: 'Administrator'
	String get permissionAdmin => 'Administrator';

	/// en: 'Can approve requests'
	String get permissionManage => 'Can approve requests';

	/// en: 'Can request'
	String get permissionRequest => 'Can request';

	/// en: 'Request'
	String get request => 'Request';

	/// en: 'Requested'
	String get requested => 'Requested';

	/// en: 'Request'
	String get requestAgain => 'Request';

	/// en: 'Processing'
	String get processing => 'Processing';

	/// en: 'Partially available'
	String get partiallyAvailable => 'Partially available';

	/// en: 'Available'
	String get available => 'Available';

	/// en: 'Already requested'
	String get alreadyRequested => 'Already requested';

	/// en: 'Blocklisted'
	String get blocklisted => 'Blocklisted';

	/// en: 'Pending'
	String get pending => 'Pending';

	/// en: 'Approved'
	String get approved => 'Approved';

	/// en: 'Declined'
	String get declined => 'Declined';

	/// en: 'Failed'
	String get failed => 'Failed';

	/// en: 'Completed'
	String get completed => 'Completed';

	/// en: 'Request "${title}"?'
	String requestConfirm({required Object title}) => 'Request "${title}"?';

	/// en: 'Request movie'
	String get requestMovie => 'Request movie';

	/// en: 'Requested'
	String get requestSuccess => 'Requested';

	/// en: 'Request failed. Try again.'
	String get requestFailed => 'Request failed. Try again.';

	/// en: 'Select seasons'
	String get selectSeasons => 'Select seasons';

	/// en: 'Season ${number}'
	String season({required Object number}) => 'Season ${number}';

	/// en: 'All seasons'
	String get allSeasons => 'All seasons';

	/// en: 'Seasons ${range}'
	String seasonsRange({required Object range}) => 'Seasons ${range}';

	/// en: '${count} seasons'
	String seasonsCount({required Object count}) => '${count} seasons';

	/// en: 'Requested by ${name}'
	String requestedBy({required Object name}) => 'Requested by ${name}';

	/// en: 'Request in 4K'
	String get fourK => 'Request in 4K';

	/// en: '4K'
	String get fourKBadge => '4K';

	/// en: '${percent}% match'
	String percentMatch({required Object percent}) => '${percent}% match';

	/// en: '${remaining} of ${limit} requests left'
	String quotaRemaining({required Object remaining, required Object limit}) => '${remaining} of ${limit} requests left';

	/// en: 'Unlimited requests'
	String get quotaUnlimited => 'Unlimited requests';

	/// en: 'Advanced options'
	String get advancedOptions => 'Advanced options';

	/// en: 'Server'
	String get server => 'Server';

	/// en: 'Quality profile'
	String get qualityProfile => 'Quality profile';

	/// en: 'Root folder'
	String get rootFolder => 'Root folder';

	/// en: 'My requests'
	String get myRequests => 'My requests';

	/// en: 'All requests'
	String get allRequests => 'All requests';

	/// en: 'All'
	String get filterAll => 'All';

	/// en: 'Pending'
	String get filterPending => 'Pending';

	/// en: 'Approved'
	String get filterApproved => 'Approved';

	/// en: 'Available'
	String get filterAvailable => 'Available';

	/// en: 'Movies'
	String get filterMovies => 'Movies';

	/// en: 'Shows'
	String get filterShows => 'Shows';

	/// en: 'Approve'
	String get approve => 'Approve';

	/// en: 'Decline'
	String get decline => 'Decline';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Cancel request'
	String get cancelRequest => 'Cancel request';

	/// en: 'Cancel this request?'
	String get cancelRequestConfirm => 'Cancel this request?';

	/// en: 'Discover on Requests'
	String get discoverTitle => 'Discover on Requests';

	/// en: 'Trending'
	String get trending => 'Trending';

	/// en: 'Popular movies'
	String get popularMovies => 'Popular movies';

	/// en: 'Popular shows'
	String get popularTv => 'Popular shows';

	/// en: 'Upcoming'
	String get upcoming => 'Upcoming';

	/// en: 'Recommendations'
	String get recommendations => 'Recommendations';

	/// en: 'Cast'
	String get cast => 'Cast';

	/// en: 'Load more'
	String get loadMore => 'Load more';

	/// en: 'Not in your library? Search on Jellyseerr / Overseerr'
	String get searchOnSeerr => 'Not in your library? Search on Jellyseerr / Overseerr';

	/// en: 'Search on Requests'
	String get searchOnSeerrShort => 'Search on Requests';

	/// en: 'No results found.'
	String get noResults => 'No results found.';

	/// en: 'Sign-in failed. Check your credentials.'
	String get errorAuth => 'Sign-in failed. Check your credentials.';

	/// en: 'You don't have permission for that.'
	String get errorForbidden => 'You don\'t have permission for that.';

	/// en: 'Couldn't reach the server. Check the URL.'
	String get errorNetwork => 'Couldn\'t reach the server. Check the URL.';

	/// en: 'Something went wrong. Try again.'
	String get errorGeneric => 'Something went wrong. Try again.';

	/// en: 'Search for a movie or show to request'
	String get searchPlaceholder => 'Search for a movie or show to request';

	/// en: 'By streaming service'
	String get byStreamingService => 'By streaming service';

	/// en: 'Show all'
	String get showAll => 'Show all';

	/// en: 'Movie'
	String get kindMovie => 'Movie';

	/// en: 'Show'
	String get kindShow => 'Show';

	/// en: '${count} requests'
	String requestCount({required Object count}) => '${count} requests';

	/// en: '1 request'
	String get oneRequest => '1 request';

	/// en: 'Type'
	String get railKind => 'Type';

	/// en: 'Genre'
	String get railGenre => 'Genre';

	/// en: 'Status'
	String get railStatus => 'Status';

	/// en: 'All genres'
	String get allGenres => 'All genres';

	/// en: 'Declined'
	String get filterDeclined => 'Declined';

	/// en: 'Popular now'
	String get discoverNow => 'Popular now';

	/// en: 'No requests are ${status} right now.'
	String noRequestsInFilter({required Object status}) => 'No requests are ${status} right now.';

	/// en: 'Nothing has been requested yet.'
	String get noRequestsYet => 'Nothing has been requested yet.';

	/// en: '4K is not allowed for movies on this account.'
	String get fourKNotAllowedMovie => '4K is not allowed for movies on this account.';

	/// en: '4K is not allowed for shows on this account.'
	String get fourKNotAllowedShow => '4K is not allowed for shows on this account.';

	/// en: 'Limit unknown. The server decides when you submit.'
	String get quotaUnknown => 'Limit unknown. The server decides when you submit.';

	/// en: 'You have reached your limit. The server will not take another request now.'
	String get quotaReached => 'You have reached your limit. The server will not take another request now.';

	/// en: 'This profile is not allowed to request.'
	String get noRequestRight => 'This profile is not allowed to request.';

	/// en: 'Check status'
	String get checkStatus => 'Check status';

	/// en: 'Not sure the request arrived'
	String get requestUncertainTitle => 'Not sure the request arrived';

	/// en: 'The connection dropped after the request was sent. Check the status first. Your choices stay as they are.'
	String get requestUncertainBody => 'The connection dropped after the request was sent. Check the status first. Your choices stay as they are.';

	/// en: 'The server does not have this request. You can submit again.'
	String get requestStillAbsent => 'The server does not have this request. You can submit again.';

	/// en: 'The status could not be read. Try again.'
	String get statusCheckFailed => 'The status could not be read. Try again.';

	/// en: 'The server refused the request'
	String get requestRefusedTitle => 'The server refused the request';

	/// en: 'You lack the rights for this, or your limit is reached. Nothing was requested.'
	String get requestRefusedForbidden => 'You lack the rights for this, or your limit is reached. Nothing was requested.';

	/// en: 'This title has already been requested. No second request was made.'
	String get requestRefusedDuplicate => 'This title has already been requested. No second request was made.';

	/// en: 'The request is in your requests and the status of the title has been reloaded.'
	String get requestDoneBody => 'The request is in your requests and the status of the title has been reloaded.';

	/// en: 'Requested: ${seasons}.'
	String requestDoneSeasons({required Object seasons}) => 'Requested: ${seasons}.';

	/// en: 'Request season ${number}'
	String requestSeason({required Object number}) => 'Request season ${number}';

	/// en: 'Request ${count} seasons'
	String requestSeasons({required Object count}) => 'Request ${count} seasons';

	/// en: '${count} of ${total} chosen'
	String seasonsChosen({required Object count, required Object total}) => '${count} of ${total} chosen';

	/// en: '${count} episodes'
	String episodeCount({required Object count}) => '${count} episodes';

	/// en: 'Server options not loaded'
	String get targetUnavailableTitle => 'Server options not loaded';

	/// en: 'Profile and root folder could not be fetched. You can still submit with the request server's defaults.'
	String get targetUnavailableBody => 'Profile and root folder could not be fetched. You can still submit with the request server\'s defaults.';

	/// en: 'Request with server default'
	String get requestWithServerDefault => 'Request with server default';

	/// en: 'No 4K server configured'
	String get no4kServerTitle => 'No 4K server configured';

	/// en: 'Turn 4K off to request in HD.'
	String get no4kServerBody => 'Turn 4K off to request in HD.';

	/// en: 'No default server for this quality'
	String get noDefaultServerTitle => 'No default server for this quality';

	/// en: 'The request server has no default instance to send this request to. Ask the admin of the server to set one.'
	String get noDefaultServerBody => 'The request server has no default instance to send this request to. Ask the admin of the server to set one.';

	/// en: 'Server default'
	String get serverDefault => 'Server default';

	/// en: 'administrators only'
	String get adminOnly => 'administrators only';

	/// en: 'Edit request'
	String get editRequest => 'Edit request';

	/// en: 'Save change'
	String get saveChange => 'Save change';

	/// en: 'Saving...'
	String get saving => 'Saving...';

	/// en: 'Quality: 4K'
	String get qualityFourK => 'Quality: 4K';

	/// en: 'Quality: standard (HD)'
	String get qualityHd => 'Quality: standard (HD)';

	/// en: 'The quality is fixed once requested. Cancel the request and request again to switch.'
	String get editQualityFixed => 'The quality is fixed once requested. Cancel the request and request again to switch.';

	/// en: 'Editing is no longer possible'
	String get editNotPendingTitle => 'Editing is no longer possible';

	/// en: 'Only a pending request can be changed. After that the server decides.'
	String get editNotPendingBody => 'Only a pending request can be changed. After that the server decides.';

	/// en: 'There is nothing you can change on this request here.'
	String get editNothingToEdit => 'There is nothing you can change on this request here.';

	/// en: 'You don't have permission for that'
	String get editForbiddenTitle => 'You don\'t have permission for that';

	/// en: 'The server refused the change. The request is as it was.'
	String get editForbiddenBody => 'The server refused the change. The request is as it was.';

	/// en: 'Not sure the change was saved'
	String get editUncertainTitle => 'Not sure the change was saved';

	/// en: 'The connection dropped after the change was sent. Check the status first. Your choice stays as it is.'
	String get editUncertainBody => 'The connection dropped after the change was sent. Check the status first. Your choice stays as it is.';

	/// en: 'The server still has the old request. You can save again.'
	String get editStillOld => 'The server still has the old request. You can save again.';

	/// en: 'The server changed nothing: none of the chosen seasons can still be requested.'
	String get editNothingSaved => 'The server changed nothing: none of the chosen seasons can still be requested.';

	/// en: 'Choose at least one season. Cancel the request to drop it entirely.'
	String get editKeepOneSeason => 'Choose at least one season. Cancel the request to drop it entirely.';

	/// en: 'Change saved'
	String get editSaved => 'Change saved';

	/// en: 'The request could not be read.'
	String get editLoadFailed => 'The request could not be read.';

	/// en: 'In this request'
	String get inThisRequest => 'In this request';

	/// en: 'Open title'
	String get openTitle => 'Open title';

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'This request is no longer pending, so there is nothing to decide.'
	String get actionsNotPending => 'This request is no longer pending, so there is nothing to decide.';

	/// en: 'You have no rights to change this request.'
	String get actionsNoRight => 'You have no rights to change this request.';

	/// en: 'your request'
	String get ownRequest => 'your request';

	/// en: 'Working'
	String get actionBusy => 'Working';

	/// en: 'The action failed. The list has been reloaded.'
	String get actionFailed => 'The action failed. The list has been reloaded.';

	/// en: 'Not sure the action went through. The list has been reloaded.'
	String get actionUncertain => 'Not sure the action went through. The list has been reloaded.';

	/// en: 'Request cancelled'
	String get requestCancelled => 'Request cancelled';

	/// en: 'Counts are only known for all requests.'
	String get countsOwnScopeNote => 'Counts are only known for all requests.';

	/// en: 'Counts not loaded.'
	String get countsNotLoaded => 'Counts not loaded.';

	/// en: 'This server cannot filter on ${status}'
	String filterUnsupportedTitle({required Object status}) => 'This server cannot filter on ${status}';

	/// en: 'It answered with requests in another status. Choose a different filter.'
	String get filterUnsupportedBody => 'It answered with requests in another status. Choose a different filter.';

	/// en: 'Your requests account is not known. Reconnect Requests in settings.'
	String get ownScopeUnknown => 'Your requests account is not known. Reconnect Requests in settings.';

	/// en: 'You have not requested anything yet.'
	String get noOwnRequestsYet => 'You have not requested anything yet.';

	/// en: 'Discover'
	String get discoverAction => 'Discover';

	/// en: 'Loading more failed'
	String get loadMoreFailed => 'Loading more failed';

	/// en: 'My request'
	String get myRequest => 'My request';

	/// en: 'Refresh status'
	String get refreshStatus => 'Refresh status';

	/// en: 'Request more seasons'
	String get requestMoreSeasons => 'Request more seasons';

	/// en: 'Open in library'
	String get openInLibrary => 'Open in library';

	/// en: 'Search in library'
	String get searchInLibrary => 'Search in library';

	/// en: 'Status not refreshed. What you see may be out of date.'
	String get statusNotRefreshed => 'Status not refreshed. What you see may be out of date.';

	/// en: 'Your request was declined.'
	String get requestDeclinedNote => 'Your request was declined.';

	/// en: 'Connect a Jellyseerr or Overseerr server to request titles.'
	String get notConfiguredBody => 'Connect a Jellyseerr or Overseerr server to request titles.';

	/// en: 'Set up'
	String get setUp => 'Set up';

	/// en: 'Requests did not answer. Only your library was searched.'
	String get searchIncomplete => 'Requests did not answer. Only your library was searched.';

	/// en: 'Via Requests'
	String get viaRequests => 'Via Requests';

	/// en: 'Requests could not search'
	String get searchIncompleteTitle => 'Requests could not search';

	/// en: 'The server did not store the change as asked. Check your choice and save again.'
	String get editNotAllSaved => 'The server did not store the change as asked. Check your choice and save again.';

	/// en: 'The server's answer does not show whether it arrived. Nothing is sent again until it does.'
	String get statusNotProven => 'The server\'s answer does not show whether it arrived. Nothing is sent again until it does.';

	/// en: 'Status unknown'
	String get statusUnknownBadge => 'Status unknown';

	/// en: 'The stored target is no longer offered by the server. It stays as it is unless you choose another.'
	String get storedTargetUnlisted => 'The stored target is no longer offered by the server. It stays as it is unless you choose another.';

	/// en: 'Requests cannot filter on this status, so no list is shown under that name.'
	String get filterUnsupportedBySource => 'Requests cannot filter on this status, so no list is shown under that name.';

	/// en: 'Scope'
	String get railScope => 'Scope';

	/// en: 'That request is no longer in your own list. It may have been handled or removed.'
	String get requestNotInOwnList => 'That request is no longer in your own list. It may have been handled or removed.';

	late final TranslationsSeerrCockpitEn cockpit = TranslationsSeerrCockpitEn.internal(_root);
}

// Path: tautulli
class TranslationsTautulliEn {
	TranslationsTautulliEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Tautulli'
	String get title => 'Tautulli';

	/// en: 'Tautulli tracks who watches what on your Plex server. Connect it to see viewers, statistics and live activity inside Pleya.'
	String get subtitle => 'Tautulli tracks who watches what on your Plex server. Connect it to see viewers, statistics and live activity inside Pleya.';

	/// en: 'Tautulli has one key that opens its whole admin API, so it stays on this device and only you see what it reports. The people you share your server with are not affected and need to set up nothing.'
	String get adminOnlyNote => 'Tautulli has one key that opens its whole admin API, so it stays on this device and only you see what it reports. The people you share your server with are not affected and need to set up nothing.';

	/// en: 'Use history for recommendations'
	String get useHistoryForRecommendations => 'Use history for recommendations';

	/// en: 'Uses viewing history from this Tautulli server to improve personal recommendations for every profile on this device. Each profile only ever gets its own history, and processing stays local in Pleya.'
	String get useHistoryForRecommendationsDescription => 'Uses viewing history from this Tautulli server to improve personal recommendations for every profile on this device. Each profile only ever gets its own history, and processing stays local in Pleya.';

	/// en: 'Two different Tautulli pairings were found for this server, so history is not being used until you reconnect the one you want to keep.'
	String get integrationConflictNote => 'Two different Tautulli pairings were found for this server, so history is not being used until you reconnect the one you want to keep.';

	/// en: 'Tautulli address'
	String get serverUrl => 'Tautulli address';

	/// en: 'http://192.168.1.10:8181 or https://tautulli.example.com'
	String get serverUrlHint => 'http://192.168.1.10:8181 or https://tautulli.example.com';

	/// en: 'How to connect'
	String get authMode => 'How to connect';

	/// en: 'Device token'
	String get modeDevice => 'Device token';

	/// en: 'In Tautulli, open Settings, Tautulli Remote App, and register a device. Paste the generated token here within five minutes. Your permanent API key stays out of the app, and you can revoke this one device later.'
	String get modeDeviceHelp => 'In Tautulli, open Settings, Tautulli Remote App, and register a device. Paste the generated token here within five minutes. Your permanent API key stays out of the app, and you can revoke this one device later.';

	/// en: 'API key'
	String get modeApiKey => 'API key';

	/// en: 'The permanent key from Settings, Web Interface. It grants full access to Tautulli, so use it only if the device token does not work for you.'
	String get modeApiKeyHelp => 'The permanent key from Settings, Web Interface. It grants full access to Tautulli, so use it only if the device token does not work for you.';

	/// en: 'Device token'
	String get deviceToken => 'Device token';

	/// en: 'API key'
	String get apiKey => 'API key';

	/// en: 'Test connection'
	String get testConnection => 'Test connection';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Connected'
	String get connected => 'Connected';

	/// en: 'Disconnect'
	String get disconnect => 'Disconnect';

	/// en: 'Disconnect Tautulli?'
	String get disconnectConfirm => 'Disconnect Tautulli?';

	/// en: 'Pleya forgets the address and the token. Viewers, statistics and live activity disappear until you connect again.'
	String get disconnectConfirmBody => 'Pleya forgets the address and the token. Viewers, statistics and live activity disappear until you connect again.';

	/// en: 'Easier on your phone or computer: the address and token are long to type with a remote.'
	String get setupOnDesktopNote => 'Easier on your phone or computer: the address and token are long to type with a remote.';

	/// en: 'Could not reach Tautulli. Check the address and whether it is reachable from this device.'
	String get errorNetwork => 'Could not reach Tautulli. Check the address and whether it is reachable from this device.';

	/// en: 'Tautulli rejected this key.'
	String get errorAuth => 'Tautulli rejected this key.';

	/// en: 'Tautulli rejected this token. A device token is only valid for five minutes, so generate a new one and try again.'
	String get errorTokenExpired => 'Tautulli rejected this token. A device token is only valid for five minutes, so generate a new one and try again.';

	/// en: 'Tautulli rejected this token, and it looks like your permanent API key rather than a device token. Switch to API key above, or register a device in Tautulli and paste that token.'
	String get errorModeMismatch => 'Tautulli rejected this token, and it looks like your permanent API key rather than a device token. Switch to API key above, or register a device in Tautulli and paste that token.';

	/// en: 'Enter the address of your Tautulli server.'
	String get errorUrlRequired => 'Enter the address of your Tautulli server.';

	/// en: 'Enter a token.'
	String get errorTokenRequired => 'Enter a token.';

	/// en: 'Something answered at that address, but it was not Tautulli. Check the address and the base path, and whether a login page sits in front of it.'
	String get errorNotTautulli => 'Something answered at that address, but it was not Tautulli. Check the address and the base path, and whether a login page sits in front of it.';

	/// en: 'Tautulli reported a server error (HTTP ${code}).'
	String errorServer({required Object code}) => 'Tautulli reported a server error (HTTP ${code}).';

	/// en: 'Connecting failed.'
	String get errorGeneric => 'Connecting failed.';
}

// Path: nowWatching
class TranslationsNowWatchingEn {
	TranslationsNowWatchingEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Now watching'
	String get title => 'Now watching';

	/// en: 'See who is watching now'
	String get tooltip => 'See who is watching now';

	/// en: '${count} streams'
	String streams({required Object count}) => '${count} streams';

	/// en: '1 stream'
	String get oneStream => '1 stream';

	/// en: '${count} transcoding'
	String transcoding({required Object count}) => '${count} transcoding';

	/// en: 'Direct play'
	String get directPlay => 'Direct play';

	/// en: 'Direct stream'
	String get directStream => 'Direct stream';

	/// en: 'Transcode'
	String get transcode => 'Transcode';

	/// en: 'Paused'
	String get paused => 'Paused';

	/// en: '${time} left'
	String remaining({required Object time}) => '${time} left';

	/// en: '${name} is watching this now'
	String watchingNow({required Object name}) => '${name} is watching this now';

	/// en: 'Hardware'
	String get hardware => 'Hardware';

	/// en: 'On your network'
	String get onLan => 'On your network';

	/// en: 'Remote'
	String get onWan => 'Remote';

	/// en: 'Tautulli did not answer'
	String get unavailable => 'Tautulli did not answer';

	/// en: 'Now watching'
	String get sidebarLabel => 'Now watching';
}

// Path: trakt
class TranslationsTraktEn {
	TranslationsTraktEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Trakt'
	String get title => 'Trakt';

	/// en: 'Connected'
	String get connected => 'Connected';

	/// en: 'Connected as @${username}'
	String connectedAs({required Object username}) => 'Connected as @${username}';

	/// en: 'Disconnect Trakt account?'
	String get disconnectConfirm => 'Disconnect Trakt account?';

	/// en: 'Pleya will stop sending events to Trakt. You can reconnect any time.'
	String get disconnectConfirmBody => 'Pleya will stop sending events to Trakt. You can reconnect any time.';

	/// en: 'Disconnected in Pleya, but Trakt did not confirm it. If needed, remove Pleya in your Trakt settings.'
	String get disconnectUnconfirmed => 'Disconnected in Pleya, but Trakt did not confirm it. If needed, remove Pleya in your Trakt settings.';

	/// en: 'Real-time scrobbling'
	String get scrobble => 'Real-time scrobbling';

	/// en: 'Send play, pause, and stop events to Trakt during playback.'
	String get scrobbleDescription => 'Send play, pause, and stop events to Trakt during playback.';

	/// en: 'Sync watched status'
	String get watchedSync => 'Sync watched status';

	/// en: 'When you mark items watched in Pleya, mark them on Trakt.'
	String get watchedSyncDescription => 'When you mark items watched in Pleya, mark them on Trakt.';

	/// en: 'Send your watching to Trakt?'
	String get sendTitle => 'Send your watching to Trakt?';

	/// en: 'Pleya sends play events and watched marks to Trakt only if you allow it. You can change this later under Trakt in Settings.'
	String get sendBody => 'Pleya sends play events and watched marks to Trakt only if you allow it. You can change this later under Trakt in Settings.';

	/// en: 'Allow'
	String get sendAllow => 'Allow';

	/// en: 'Not now'
	String get sendDecline => 'Not now';
}

// Path: trackers
class TranslationsTrackersEn {
	TranslationsTrackersEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Trackers'
	String get title => 'Trackers';

	/// en: 'Sync watch progress with Trakt and other services.'
	String get hubSubtitle => 'Sync watch progress with Trakt and other services.';

	/// en: 'Not connected'
	String get notConnected => 'Not connected';

	/// en: 'Connected as @${username}'
	String connectedAs({required Object username}) => 'Connected as @${username}';

	/// en: 'Track progress automatically'
	String get scrobble => 'Track progress automatically';

	/// en: 'Update your list when you finish an episode or movie.'
	String get scrobbleDescription => 'Update your list when you finish an episode or movie.';

	/// en: 'Disconnect ${service}?'
	String disconnectConfirm({required Object service}) => 'Disconnect ${service}?';

	/// en: 'Pleya will stop updating ${service}. Reconnect any time.'
	String disconnectConfirmBody({required Object service}) => 'Pleya will stop updating ${service}. Reconnect any time.';

	/// en: 'Couldn't connect to ${service}. Try again.'
	String connectFailed({required Object service}) => 'Couldn\'t connect to ${service}. Try again.';

	late final TranslationsTrackersServicesEn services = TranslationsTrackersServicesEn.internal(_root);
	late final TranslationsTrackersDeviceCodeEn deviceCode = TranslationsTrackersDeviceCodeEn.internal(_root);
	late final TranslationsTrackersOauthProxyEn oauthProxy = TranslationsTrackersOauthProxyEn.internal(_root);
	late final TranslationsTrackersLibraryFilterEn libraryFilter = TranslationsTrackersLibraryFilterEn.internal(_root);
}

// Path: addServer
class TranslationsAddServerEn {
	TranslationsAddServerEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Add Jellyfin server'
	String get addJellyfinTitle => 'Add Jellyfin server';

	/// en: 'Server URLs'
	String get serverUrls => 'Server URLs';

	/// en: 'Multiple URLs allowed, separated by commas.'
	String get serverUrlsHelper => 'Multiple URLs allowed, separated by commas.';

	/// en: 'Find server'
	String get findServer => 'Find server';

	/// en: 'Looking for servers on your network...'
	String get searchingLocalServers => 'Looking for servers on your network...';

	/// en: 'Servers on your network'
	String get localServers => 'Servers on your network';

	/// en: 'Username'
	String get username => 'Username';

	/// en: 'Password'
	String get password => 'Password';

	/// en: 'Sign in'
	String get signIn => 'Sign in';

	/// en: 'Change'
	String get change => 'Change';

	/// en: 'Required'
	String get required => 'Required';

	/// en: 'Could not reach the server'
	String get couldNotReachServer => 'Could not reach the server';

	/// en: 'Sign-in failed'
	String get signInFailed => 'Sign-in failed';

	/// en: 'Quick Connect failed'
	String get quickConnectFailed => 'Quick Connect failed';

	/// en: 'Sign in with Plex'
	String get addPlexTitle => 'Sign in with Plex';

	/// en: 'The code expired before sign-in. Please try again.'
	String get pinExpired => 'The code expired before sign-in. Please try again.';

	/// en: 'Already signed in to Plex. Sign out to switch accounts.'
	String get duplicatePlexAccount => 'Already signed in to Plex. Sign out to switch accounts.';

	/// en: 'Failed to register account'
	String get failedToRegisterAccount => 'Failed to register account';

	/// en: 'Enter your Jellyfin server URL'
	String get enterJellyfinUrlError => 'Enter your Jellyfin server URL';

	/// en: 'Enter your Emby server URL'
	String get enterEmbyUrlError => 'Enter your Emby server URL';

	/// en: 'Add connection'
	String get addConnectionTitle => 'Add connection';

	/// en: 'Add to ${name}'
	String addConnectionTitleScoped({required Object name}) => 'Add to ${name}';

	/// en: 'Sign in with Plex'
	String get signInWithPlexCard => 'Sign in with Plex';

	/// en: 'Authorize this device. Shared servers are added.'
	String get signInWithPlexCardSubtitle => 'Authorize this device. Shared servers are added.';

	/// en: 'Authorize a Plex account. Home users become profiles.'
	String get signInWithPlexCardSubtitleScoped => 'Authorize a Plex account. Home users become profiles.';

	/// en: 'Connect to Jellyfin'
	String get connectToJellyfinCard => 'Connect to Jellyfin';

	/// en: 'Enter your server URL, username, and password.'
	String get connectToJellyfinCardSubtitle => 'Enter your server URL, username, and password.';

	/// en: 'Sign in to a Jellyfin server. Binds to ${name}.'
	String connectToJellyfinCardSubtitleScoped({required Object name}) => 'Sign in to a Jellyfin server. Binds to ${name}.';

	/// en: 'Add Emby server'
	String get addEmbyTitle => 'Add Emby server';

	/// en: 'Connect to Emby'
	String get connectToEmbyCard => 'Connect to Emby';

	/// en: 'Sign in to an Emby server. Binds to ${name}.'
	String connectToEmbyCardSubtitleScoped({required Object name}) => 'Sign in to an Emby server. Binds to ${name}.';

	/// en: 'Connect to Pleya Server'
	String get connectToPleyaServerCard => 'Connect to Pleya Server';

	/// en: 'Your own server. Enter its address to continue.'
	String get connectToPleyaServerCardSubtitle => 'Your own server. Enter its address to continue.';

	/// en: 'Sign in to a Pleya Server. Binds to ${name}.'
	String connectToPleyaServerCardSubtitleScoped({required Object name}) => 'Sign in to a Pleya Server. Binds to ${name}.';

	/// en: 'Add Pleya Server'
	String get addPleyaServerTitle => 'Add Pleya Server';

	/// en: 'Enter your Pleya Server address'
	String get enterPleyaServerUrlError => 'Enter your Pleya Server address';

	/// en: 'Server address'
	String get pleyaServerAddressLabel => 'Server address';

	/// en: 'http://192.168.1.10:8832'
	String get pleyaServerAddressHint => 'http://192.168.1.10:8832';

	/// en: 'Continue'
	String get pleyaServerFindServer => 'Continue';

	/// en: 'Change server'
	String get pleyaServerChangeServer => 'Change server';

	/// en: 'First run'
	String get pleyaServerSetupTitle => 'First run';

	/// en: 'This server has no owner yet. The setup code is printed on its console at first start.'
	String get pleyaServerSetupExplainer => 'This server has no owner yet. The setup code is printed on its console at first start.';

	/// en: 'Setup code'
	String get pleyaServerSetupCodeLabel => 'Setup code';

	/// en: 'Create owner'
	String get pleyaServerCreateOwner => 'Create owner';

	/// en: 'Choose a password of at least 8 characters'
	String get pleyaServerPasswordTooShort => 'Choose a password of at least 8 characters';

	/// en: 'This server does not accept a password sign-in. Update Pleya to a version that speaks its method.'
	String get pleyaServerNoPasswordMethod => 'This server does not accept a password sign-in. Update Pleya to a version that speaks its method.';

	/// en: 'No Pleya Server answers at this address'
	String get pleyaServerNotFound => 'No Pleya Server answers at this address';

	/// en: 'This server and this app do not understand each other's version. Update both and try again.'
	String get pleyaServerOtherVersion => 'This server and this app do not understand each other\'s version. Update both and try again.';

	/// en: 'This server already has an owner. You sign in with the details you just entered.'
	String get pleyaServerOwnerExists => 'This server already has an owner. You sign in with the details you just entered.';

	/// en: 'That username and password do not match'
	String get pleyaServerWrongCredentials => 'That username and password do not match';

	/// en: 'That setup code is not valid or has expired'
	String get pleyaServerSetupCodeInvalid => 'That setup code is not valid or has expired';

	/// en: 'Too many attempts. Wait a moment and try again.'
	String get pleyaServerTooManyAttempts => 'Too many attempts. Wait a moment and try again.';

	/// en: 'Too many attempts. Try again in ${seconds} s.'
	String pleyaServerTooManyAttemptsWait({required Object seconds}) => 'Too many attempts. Try again in ${seconds} s.';

	/// en: 'Connected to ${name}'
	String pleyaServerConnected({required Object name}) => 'Connected to ${name}';

	/// en: 'Borrow from another profile'
	String get borrowFromAnotherProfile => 'Borrow from another profile';

	/// en: 'Reuse another profile's connection. PIN-protected profiles require a PIN.'
	String get borrowFromAnotherProfileSubtitle => 'Reuse another profile\'s connection. PIN-protected profiles require a PIN.';
}

// Path: addLocalFolder
class TranslationsAddLocalFolderEn {
	TranslationsAddLocalFolderEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Local Folder'
	String get cardTitle => 'Local Folder';

	/// en: 'Browse media files from a folder on your device'
	String get cardSubtitle => 'Browse media files from a folder on your device';

	/// en: 'Add Local Folder'
	String get title => 'Add Local Folder';

	/// en: 'Select a folder on your device containing movies or TV shows. Pleya will scan the folder structure and list your media.'
	String get description => 'Select a folder on your device containing movies or TV shows. Pleya will scan the folder structure and list your media.';

	/// en: 'Library type'
	String get libraryType => 'Library type';

	/// en: 'Movies'
	String get typeMovies => 'Movies';

	/// en: 'TV Shows'
	String get typeTvShows => 'TV Shows';

	/// en: 'Mixed'
	String get typeMixed => 'Mixed';

	/// en: 'Directory'
	String get directory => 'Directory';

	/// en: 'Choose a directory…'
	String get chooseDirectory => 'Choose a directory…';

	/// en: 'Display name'
	String get nameLabel => 'Display name';

	/// en: 'e.g. My Movies'
	String get nameHint => 'e.g. My Movies';

	/// en: 'Add folder'
	String get save => 'Add folder';

	/// en: 'Failed to add local folder'
	String get saveError => 'Failed to add local folder';

	/// en: '${count} items found in folder'
	String entriesFound({required Object count}) => '${count} items found in folder';
}

// Path: pleyaShare
class TranslationsPleyaShareEn {
	TranslationsPleyaShareEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pleya Share'
	String get cardTitle => 'Pleya Share';

	/// en: 'Connect to another Pleya device sharing its media'
	String get cardSubtitle => 'Connect to another Pleya device sharing its media';

	/// en: 'Share my media'
	String get hostTitle => 'Share my media';

	/// en: 'Other Pleya devices on this network can browse, stream, and download your local folders. Keep this screen open while sharing.'
	String get hostDescription => 'Other Pleya devices on this network can browse, stream, and download your local folders. Keep this screen open while sharing.';

	/// en: 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running while your device is locked.'
	String get hostDescriptionIos => 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running while your device is locked.';

	/// en: 'How Pleya Share works'
	String get howItWorksTitle => 'How Pleya Share works';

	/// en: 'One device is the server: it shares its local folders. Other Pleya devices pair once with the QR code or the 6-digit code and can then browse, stream, and download from it. • On newer devices (iOS 26+, most Android phones) devices also find each other directly via Wi-Fi Aware, with no hotspot or router at all. • Works over Wi-Fi, a personal hotspot, or a cable: ethernet adapters, or USB-C with USB tethering enabled on the host (Android, or iPhone to a computer). Direct iPhone-to-iPad over USB is not supported by iOS. No internet needed. • Paired devices reconnect automatically — pairing is needed only once. • Watch progress and artwork sync with your Plex or Jellyfin account when available.'
	String get howItWorksBody => 'One device is the server: it shares its local folders. Other Pleya devices pair once with the QR code or the 6-digit code and can then browse, stream, and download from it.\n\n• On newer devices (iOS 26+, most Android phones) devices also find each other directly via Wi-Fi Aware, with no hotspot or router at all.\n• Works over Wi-Fi, a personal hotspot, or a cable: ethernet adapters, or USB-C with USB tethering enabled on the host (Android, or iPhone to a computer). Direct iPhone-to-iPad over USB is not supported by iOS. No internet needed.\n• Paired devices reconnect automatically — pairing is needed only once.\n• Watch progress and artwork sync with your Plex or Jellyfin account when available.';

	/// en: 'Share local folders'
	String get hostToggle => 'Share local folders';

	/// en: 'Add a local folder first — there is nothing to share yet.'
	String get noLocalFolders => 'Add a local folder first — there is nothing to share yet.';

	/// en: 'Pairing code'
	String get pairCodeLabel => 'Pairing code';

	/// en: 'Enter this code on the other device. The code changes after each successful pairing.'
	String get pairCodeHint => 'Enter this code on the other device. The code changes after each successful pairing.';

	/// en: 'New code'
	String get regenerateCode => 'New code';

	/// en: 'Paired devices'
	String get pairedDevices => 'Paired devices';

	/// en: 'No devices paired yet'
	String get noGuests => 'No devices paired yet';

	/// en: 'Remove device'
	String get revokeGuest => 'Remove device';

	/// en: 'Connect to Pleya Share'
	String get joinTitle => 'Connect to Pleya Share';

	/// en: 'Pick a host found on your network or enter its address, then type the 6-digit code shown on that device.'
	String get joinDescription => 'Pick a host found on your network or enter its address, then type the 6-digit code shown on that device.';

	/// en: 'Hosts on your network'
	String get hostsFound => 'Hosts on your network';

	/// en: 'Searching for hosts…'
	String get searching => 'Searching for hosts…';

	/// en: 'No hosts found. Make sure sharing is turned on and both devices are on the same network.'
	String get noHostsFound => 'No hosts found. Make sure sharing is turned on and both devices are on the same network.';

	/// en: 'Search again'
	String get refresh => 'Search again';

	/// en: 'Host address (IP)'
	String get manualHost => 'Host address (IP)';

	/// en: '6-digit code'
	String get codeLabel => '6-digit code';

	/// en: 'Scan QR code'
	String get scanQr => 'Scan QR code';

	/// en: 'Point the camera at the QR code on the host device'
	String get scanQrHint => 'Point the camera at the QR code on the host device';

	/// en: 'Camera access is needed to scan the QR code.'
	String get cameraPermissionDenied => 'Camera access is needed to scan the QR code.';

	/// en: 'Connect'
	String get connect => 'Connect';

	/// en: 'Pairing failed. Check the code and try again.'
	String get pairFailed => 'Pairing failed. Check the code and try again.';

	/// en: 'Connected to $name'
	String paired({required Object name}) => 'Connected to ${name}';

	/// en: 'Host not reachable. Check the address and network.'
	String get pairUnreachable => 'Host not reachable. Check the address and network.';

	/// en: 'Add a local folder'
	String get addFolder => 'Add a local folder';

	/// en: 'Sharing media'
	String get notificationTitle => 'Sharing media';

	/// en: 'Other Pleya devices can stream your local folders'
	String get notificationText => 'Other Pleya devices can stream your local folders';

	/// en: 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running in the background with a notification.'
	String get hostDescriptionAndroid => 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running in the background with a notification.';

	/// en: 'Scanning the network…'
	String get scanningSubnet => 'Scanning the network…';
}

// Path: sourcePicker
class TranslationsSourcePickerEn {
	TranslationsSourcePickerEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Choose where to play'
	String get playTitle => 'Choose where to play';

	/// en: 'Choose a source for the details'
	String get detailsTitle => 'Choose a source for the details';

	/// en: 'Available on 1 server'
	String get availableOnOneServer => 'Available on 1 server';

	/// en: 'Available on ${count} servers'
	String availableOnManyServers({required Object count}) => 'Available on ${count} servers';

	/// en: '1 server could not be checked'
	String get oneServerUnchecked => '1 server could not be checked';

	/// en: '${count} servers could not be checked'
	String manyServersUnchecked({required Object count}) => '${count} servers could not be checked';

	/// en: 'Checking more sources…'
	String get checkingMoreSources => 'Checking more sources…';

	/// en: 'Last used'
	String get lastUsed => 'Last used';

	/// en: 'Current source'
	String get currentSource => 'Current source';

	/// en: 'Not available'
	String get unavailable => 'Not available';

	/// en: 'Sign in required'
	String get signInRequired => 'Sign in required';

	/// en: 'Resume at ${position}'
	String resumeAt({required Object position}) => 'Resume at ${position}';

	/// en: 'Watched'
	String get watched => 'Watched';

	/// en: 'No source is currently reachable.'
	String get noneReachableTitle => 'No source is currently reachable.';

	/// en: 'Sign in again to reach this title.'
	String get reauthRequiredTitle => 'Sign in again to reach this title.';

	/// en: 'Manage servers'
	String get manageServers => 'Manage servers';

	/// en: 'Source'
	String get source => 'Source';

	/// en: 'Source: ${source}'
	String sourceLabel({required Object source}) => 'Source: ${source}';

	/// en: 'Change'
	String get change => 'Change';

	/// en: 'This source could not be played.'
	String get playbackFailedTitle => 'This source could not be played.';

	/// en: 'This title could not be loaded.'
	String get detailLoadFailedTitle => 'This title could not be loaded.';

	/// en: 'Choose another source'
	String get chooseAnotherSource => 'Choose another source';

	/// en: 'Source ${index} of ${count}: ${description}'
	String rowSemantics({required Object index, required Object count, required Object description}) => 'Source ${index} of ${count}: ${description}';

	/// en: 'Preferred server'
	String get preferredServer => 'Preferred server';

	/// en: 'Always use ${server}'
	String setPreferredServer({required Object server}) => 'Always use ${server}';

	/// en: 'Play on ${server}'
	String playOnServer({required Object server}) => 'Play on ${server}';
}

// Path: unifiedCatalog
class TranslationsUnifiedCatalogEn {
	TranslationsUnifiedCatalogEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Movies'
	String get moviesTitle => 'Movies';

	/// en: 'Series'
	String get seriesTitle => 'Series';

	/// en: '${count} sources'
	String sources({required Object count}) => '${count} sources';

	/// en: 'All sources'
	String get allSources => 'All sources';

	/// en: '1 source'
	String get oneSource => '1 source';

	/// en: '${count} seasons'
	String seasons({required Object count}) => '${count} seasons';

	/// en: '1 season'
	String get oneSeason => '1 season';

	/// en: '${count} titles'
	String titleCount({required Object count}) => '${count} titles';

	/// en: '1 title'
	String get oneTitle => '1 title';

	/// en: '${count} titles loaded'
	String titlesLoaded({required Object count}) => '${count} titles loaded';

	/// en: 'Jump to'
	String get jumpTo => 'Jump to';

	/// en: 'Load more'
	String get loadMore => 'Load more';

	/// en: 'Loading more…'
	String get loadingMore => 'Loading more…';

	late final TranslationsUnifiedCatalogSortEn sort = TranslationsUnifiedCatalogSortEn.internal(_root);
	late final TranslationsUnifiedCatalogRailEn rail = TranslationsUnifiedCatalogRailEn.internal(_root);
	late final TranslationsUnifiedCatalogFiltersEn filters = TranslationsUnifiedCatalogFiltersEn.internal(_root);
	late final TranslationsUnifiedCatalogStatesEn states = TranslationsUnifiedCatalogStatesEn.internal(_root);
	late final TranslationsUnifiedCatalogSemanticsEn semantics = TranslationsUnifiedCatalogSemanticsEn.internal(_root);
	late final TranslationsUnifiedCatalogDiscoveryEn discovery = TranslationsUnifiedCatalogDiscoveryEn.internal(_root);
	late final TranslationsUnifiedCatalogHomeEn home = TranslationsUnifiedCatalogHomeEn.internal(_root);
	late final TranslationsUnifiedCatalogHomeRowsEn homeRows = TranslationsUnifiedCatalogHomeRowsEn.internal(_root);

	/// en: '1 play'
	String get onePlay => '1 play';

	/// en: '${count} plays'
	String plays({required Object count}) => '${count} plays';
}

// Path: tvNavigation
class TranslationsTvNavigationEn {
	TranslationsTvNavigationEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'current section'
	String get activeDestination => 'current section';

	/// en: 'needs attention'
	String get attentionRequired => 'needs attention';
}

// Path: tvMyPleya
class TranslationsTvMyPleyaEn {
	TranslationsTvMyPleyaEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'My content'
	String get groupContent => 'My content';

	/// en: 'Libraries and sources'
	String get groupSources => 'Libraries and sources';

	/// en: 'Pleya'
	String get groupPleya => 'Pleya';

	/// en: '${online} of ${total} servers online'
	String serversOnline({required Object online, required Object total}) => '${online} of ${total} servers online';

	/// en: 'No servers connected'
	String get noServers => 'No servers connected';

	/// en: 'Online'
	String get statusOnline => 'Online';

	/// en: 'Servers'
	String get servers => 'Servers';

	/// en: 'Activity'
	String get activity => 'Activity';

	/// en: 'Logs'
	String get logs => 'Logs';

	/// en: 'Saved films and series'
	String get watchlistSubtitle => 'Saved films and series';

	/// en: 'Requests and discovery'
	String get requestsSubtitle => 'Requests and discovery';

	/// en: 'Offline and sync rules'
	String get downloadsSubtitle => 'Offline and sync rules';

	/// en: 'Media, collections, playlists'
	String get librariesSubtitle => 'Media, collections, playlists';

	/// en: 'Manage media libraries'
	String get libraryManagementSubtitle => 'Manage media libraries';

	/// en: 'Browse collections across libraries'
	String get collectionsSubtitle => 'Browse collections across libraries';

	/// en: 'Playlists from connected servers'
	String get playlistsSubtitle => 'Playlists from connected servers';

	/// en: 'Connections and local sources'
	String get serversSubtitle => 'Connections and local sources';

	/// en: 'Now watching'
	String get activitySubtitle => 'Now watching';

	/// en: 'Watch in sync with friends'
	String get watchTogetherSubtitle => 'Watch in sync with friends';

	/// en: 'Display, player, trackers'
	String get settingsSubtitle => 'Display, player, trackers';

	/// en: 'Log files and crash reporting'
	String get logsSubtitle => 'Log files and crash reporting';

	/// en: 'Version and licences'
	String get aboutSubtitle => 'Version and licences';

	/// en: 'Sign out on this device'
	String get logoutSubtitle => 'Sign out on this device';

	late final TranslationsTvMyPleyaSemanticsEn semantics = TranslationsTvMyPleyaSemanticsEn.internal(_root);

	/// en: '${count} libraries'
	String libraryCount({required Object count}) => '${count} libraries';

	/// en: 'Your personal space'
	String get eyebrow => 'Your personal space';

	/// en: 'Your world, ${name}.'
	String heading({required Object name}) => 'Your world, ${name}.';

	/// en: 'Your world.'
	String get headingNoName => 'Your world.';

	/// en: 'Keep what you love. Find it again without effort.'
	String get subline => 'Keep what you love. Find it again without effort.';

	/// en: 'Big P · your assistant'
	String get bigPEyebrow => 'Big P · your assistant';

	/// en: 'What do you want to watch?'
	String get bigPTitle => 'What do you want to watch?';

	/// en: 'Ask, discover and find something good faster.'
	String get bigPSubtitle => 'Ask, discover and find something good faster.';

	/// en: 'Ask Big P'
	String get bigPAction => 'Ask Big P';

	/// en: 'Quick links'
	String get quickLinks => 'Quick links';
}

// Path: tvAccountMenu
class TranslationsTvAccountMenuEn {
	TranslationsTvAccountMenuEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Profile'
	String get title => 'Profile';

	/// en: 'Signed in as ${name}'
	String signedInAs({required Object name}) => 'Signed in as ${name}';

	/// en: 'Switch profile'
	String get switchProfile => 'Switch profile';

	/// en: 'Choose another profile'
	String get switchProfileSubtitle => 'Choose another profile';

	/// en: 'Sign out'
	String get logout => 'Sign out';

	/// en: 'Confirm before you sign out'
	String get logoutSubtitle => 'Confirm before you sign out';
}

// Path: tvOfflineHome
class TranslationsTvOfflineHomeEn {
	TranslationsTvOfflineHomeEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'No server reachable'
	String get title => 'No server reachable';

	/// en: 'None of your servers are answering right now. Reconnect once one is back online — My Pleya and Settings stay reachable while you wait.'
	String get body => 'None of your servers are answering right now. Reconnect once one is back online — My Pleya and Settings stay reachable while you wait.';

	/// en: 'Manage servers'
	String get manageServers => 'Manage servers';
}

// Path: tvContextMenu
class TranslationsTvContextMenuEn {
	TranslationsTvContextMenuEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Actions'
	String get title => 'Actions';

	/// en: 'Action ${index} of ${count}: ${label}'
	String menuSemantics({required Object index, required Object count, required Object label}) => 'Action ${index} of ${count}: ${label}';

	/// en: 'No source is currently reachable, so this cannot be changed right now.'
	String get noUsableSource => 'No source is currently reachable, so this cannot be changed right now.';

	/// en: 'Done on all ${count} sources'
	String doneOnAll({required Object count}) => 'Done on all ${count} sources';

	/// en: 'Done on ${done} of ${total} sources. The rest will be retried when they are back online.'
	String doneOnSome({required Object done, required Object total}) => 'Done on ${done} of ${total} sources. The rest will be retried when they are back online.';

	/// en: 'Done on ${done} of ${total} sources.'
	String doneOnSomeNoRetry({required Object done, required Object total}) => 'Done on ${done} of ${total} sources.';

	/// en: 'That did not work'
	String get failed => 'That did not work';

	/// en: 'More Info'
	String get moreInfo => 'More Info';

	/// en: 'Change Source'
	String get changeSource => 'Change Source';
}

// Path: languageSettings
class TranslationsLanguageSettingsEn {
	TranslationsLanguageSettingsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Language & subtitles'
	String get title => 'Language & subtitles';

	/// en: 'Audio and subtitle languages, and the series that keep their own'
	String get description => 'Audio and subtitle languages, and the series that keep their own';

	/// en: 'Global preference'
	String get globalHeader => 'Global preference';

	/// en: 'Pleya profile ${name} · applies to everything without a series preference of its own'
	String globalOwner({required Object name}) => 'Pleya profile ${name} · applies to everything without a series preference of its own';

	/// en: 'Pleya profile · applies to everything without a series preference of its own'
	String get globalOwnerNoProfile => 'Pleya profile · applies to everything without a series preference of its own';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'Without that language, the file's own default track'
	String get audioFallbackNote => 'Without that language, the file\'s own default track';

	/// en: 'Subtitles'
	String get subtitles => 'Subtitles';

	/// en: 'Preferred language for everything'
	String get subtitlesNote => 'Preferred language for everything';

	/// en: 'Subtitle fallback language'
	String get subtitleFallback => 'Subtitle fallback language';

	/// en: 'Used when your preferred language is missing. Missing as well, and subtitles go off'
	String get subtitleFallbackNote => 'Used when your preferred language is missing. Missing as well, and subtitles go off';

	/// en: 'Show subtitles'
	String get subtitleDisplay => 'Show subtitles';

	/// en: 'When subtitles come on by themselves'
	String get subtitleDisplayNote => 'When subtitles come on by themselves';

	/// en: 'With foreign audio'
	String get subtitleDisplayForeign => 'With foreign audio';

	/// en: 'Always'
	String get subtitleDisplayAlways => 'Always';

	/// en: 'Never automatically'
	String get subtitleDisplayNever => 'Never automatically';

	/// en: 'Original language'
	String get originalLanguage => 'Original language';

	/// en: 'No preference'
	String get noPreference => 'No preference';

	/// en: 'off'
	String get off => 'off';

	/// en: 'global'
	String get global => 'global';

	/// en: 'forced'
	String get forced => 'forced';

	/// en: 'Remembering'
	String get rememberHeader => 'Remembering';

	/// en: 'Series preferences'
	String get seriesHeader => 'Series preferences';

	/// en: '${count} series · they appear by themselves when you pick another language during a series'
	String seriesCount({required Object count}) => '${count} series · they appear by themselves when you pick another language during a series';

	/// en: 'Series preferences appear by themselves when you pick another language during a series.'
	String get seriesEmpty => 'Series preferences appear by themselves when you pick another language during a series.';

	/// en: 'Select a series to see its preference or to put it back to the global one. An episode that is missing the language changes nothing here.'
	String get seriesFootnote => 'Select a series to see its preference or to put it back to the global one. An episode that is missing the language changes nothing here.';

	/// en: 'This list is full, for all profiles together. A new choice drops the oldest one.'
	String get seriesFull => 'This list is full, for all profiles together. A new choice drops the oldest one.';

	/// en: 'Audio: ${audio} · Subtitles: ${subtitles}'
	String rowLanguages({required Object audio, required Object subtitles}) => 'Audio: ${audio} · Subtitles: ${subtitles}';

	/// en: 'Chosen on ${date} at ${episode} · ${device}'
	String rowOrigin({required Object date, required Object episode, required Object device}) => 'Chosen on ${date} at ${episode} · ${device}';

	/// en: 'Chosen on ${date} · ${device}'
	String rowOriginNoEpisode({required Object date, required Object device}) => 'Chosen on ${date} · ${device}';

	/// en: 'Chosen on ${date}'
	String rowOriginNoDevice({required Object date}) => 'Chosen on ${date}';

	/// en: 'Series preference, chosen on ${date} at ${episode} on ${device}.'
	String sheetOriginEpisode({required Object date, required Object episode, required Object device}) => 'Series preference, chosen on ${date} at ${episode} on ${device}.';

	/// en: 'Series preference, chosen on ${date}.'
	String sheetOrigin({required Object date}) => 'Series preference, chosen on ${date}.';

	/// en: 'Applies wherever Pleya recognises this series as the same one.'
	String get sheetScopeLogical => 'Applies wherever Pleya recognises this series as the same one.';

	/// en: 'Applies on the source it was chosen on.'
	String get sheetScopeServer => 'Applies on the source it was chosen on.';

	/// en: 'Pleya profile: ${value}'
	String sheetProfileValue({required Object value}) => 'Pleya profile: ${value}';

	/// en: 'Use global preference'
	String get useGlobal => 'Use global preference';

	/// en: 'clears this series preference'
	String get useGlobalNote => 'clears this series preference';

	/// en: 'You pick a different language while watching, in the info panel.'
	String get sheetFooter => 'You pick a different language while watching, in the info panel.';

	/// en: '${kind}: ${language} · remembered for ${title}'
	String toastRemembered({required Object kind, required Object language, required Object title}) => '${kind}: ${language} · remembered for ${title}';

	/// en: 'The next episodes start this way. Your global preference stays ${global}.'
	String toastRememberedDetail({required Object global}) => 'The next episodes start this way. Your global preference stays ${global}.';

	/// en: 'The next episodes start this way.'
	String get toastRememberedDetailNoGlobal => 'The next episodes start this way.';

	/// en: '${kind}: ${language} · this playback only'
	String toastSessionOnly({required Object kind, required Object language}) => '${kind}: ${language} · this playback only';

	/// en: 'Remembering per series is off, so nothing was stored for ${title}.'
	String toastSessionOnlyDetail({required Object title}) => 'Remembering per series is off, so nothing was stored for ${title}.';

	/// en: 'No ${wanted} ${kind} in this episode · now ${actual}'
	String toastFallback({required Object wanted, required Object kind, required Object actual}) => 'No ${wanted} ${kind} in this episode · now ${actual}';

	/// en: 'No ${wanted} subtitles in this episode · subtitles off'
	String toastFallbackOff({required Object wanted}) => 'No ${wanted} subtitles in this episode · subtitles off';

	/// en: 'Your preference for ${title} stays ${wanted} and applies again as soon as an episode has it.'
	String toastFallbackDetailSeries({required Object title, required Object wanted}) => 'Your preference for ${title} stays ${wanted} and applies again as soon as an episode has it.';

	/// en: 'Your global preference stays ${wanted} and applies again as soon as an episode has it.'
	String toastFallbackDetailGlobal({required Object wanted}) => 'Your global preference stays ${wanted} and applies again as soon as an episode has it.';

	/// en: 'Audio'
	String get kindAudio => 'Audio';

	/// en: 'Subtitles'
	String get kindSubtitles => 'Subtitles';
}

// Path: assistant
class TranslationsAssistantEn {
	TranslationsAssistantEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final TranslationsAssistantHouseholdEn household = TranslationsAssistantHouseholdEn.internal(_root);
	late final TranslationsAssistantKidsEn kids = TranslationsAssistantKidsEn.internal(_root);
	late final TranslationsAssistantMemoryEn memory = TranslationsAssistantMemoryEn.internal(_root);

	/// en: 'Big P'
	String get tileTitle => 'Big P';

	/// en: 'Pleya Assistant'
	String get tileSubtitle => 'Pleya Assistant';

	/// en: 'AI provider'
	String get providerLabel => 'AI provider';

	late final TranslationsAssistantMobileEn mobile = TranslationsAssistantMobileEn.internal(_root);
	late final TranslationsAssistantLockedEn locked = TranslationsAssistantLockedEn.internal(_root);
	late final TranslationsAssistantSetupEn setup = TranslationsAssistantSetupEn.internal(_root);
	late final TranslationsAssistantIdleEn idle = TranslationsAssistantIdleEn.internal(_root);
	late final TranslationsAssistantExamplesEn examples = TranslationsAssistantExamplesEn.internal(_root);
	late final TranslationsAssistantListeningEn listening = TranslationsAssistantListeningEn.internal(_root);
	late final TranslationsAssistantWorkingEn working = TranslationsAssistantWorkingEn.internal(_root);
	late final TranslationsAssistantStepsEn steps = TranslationsAssistantStepsEn.internal(_root);
	late final TranslationsAssistantJobsEn jobs = TranslationsAssistantJobsEn.internal(_root);
	late final TranslationsAssistantResultEn result = TranslationsAssistantResultEn.internal(_root);
	late final TranslationsAssistantActionsEn actions = TranslationsAssistantActionsEn.internal(_root);
	late final TranslationsAssistantConfirmEn confirm = TranslationsAssistantConfirmEn.internal(_root);
	late final TranslationsAssistantNotesEn notes = TranslationsAssistantNotesEn.internal(_root);
	late final TranslationsAssistantEndsEn ends = TranslationsAssistantEndsEn.internal(_root);

	/// en: 'Hold Play/Pause to call Big P'
	String get summonHint => 'Hold Play/Pause to call Big P';

	/// en: 'Ask Big P'
	String get contextAction => 'Ask Big P';

	late final TranslationsAssistantSettingsEn settings = TranslationsAssistantSettingsEn.internal(_root);
	late final TranslationsAssistantTasksEn tasks = TranslationsAssistantTasksEn.internal(_root);

	/// en: 'You asked:'
	String get youAsked => 'You asked:';

	late final TranslationsAssistantOptionEn option = TranslationsAssistantOptionEn.internal(_root);
	late final TranslationsAssistantDisplaysEn displays = TranslationsAssistantDisplaysEn.internal(_root);
	late final TranslationsAssistantClarifyEn clarify = TranslationsAssistantClarifyEn.internal(_root);
	late final TranslationsAssistantFollowUpEn followUp = TranslationsAssistantFollowUpEn.internal(_root);
	late final TranslationsAssistantMatchEn match = TranslationsAssistantMatchEn.internal(_root);
}

// Path: playbackHandoff
class TranslationsPlaybackHandoffEn {
	TranslationsPlaybackHandoffEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pleya Fly'
	String get button => 'Pleya Fly';

	/// en: 'Keep watching on another device'
	String get description => 'Keep watching on another device';

	/// en: 'Pleya Fly'
	String get title => 'Pleya Fly';

	/// en: '$title · continue from $time'
	String resumeFrom({required Object title, required Object time}) => '${title} · continue from ${time}';

	/// en: 'This iPhone'
	String get thisIphone => 'This iPhone';

	/// en: 'This iPad'
	String get thisIpad => 'This iPad';

	/// en: 'Playing now'
	String get playingHere => 'Playing now';

	/// en: 'Plays here until the Apple TV starts'
	String get playingUntil => 'Plays here until the Apple TV starts';

	/// en: 'Apple TV · Pleya open'
	String get tvReady => 'Apple TV · Pleya open';

	/// en: 'Starting on the Apple TV…'
	String get starting => 'Starting on the Apple TV…';

	/// en: 'The Apple TV switches to the $profile profile…'
	String switching({required Object profile}) => 'The Apple TV switches to the ${profile} profile…';

	/// en: 'Enter the PIN for $profile on the Apple TV'
	String switchingPin({required Object profile}) => 'Enter the PIN for ${profile} on the Apple TV';

	/// en: 'PIN not entered on the Apple TV. It keeps playing here.'
	String get pinNotEntered => 'PIN not entered on the Apple TV. It keeps playing here.';

	/// en: 'Uses another profile. Pick your profile on the Apple TV and try again.'
	String get wrongProfile => 'Uses another profile. Pick your profile on the Apple TV and try again.';

	/// en: 'Not AirPlay: Pleya on the Apple TV plays it by itself. Not listed? Open Pleya on the Apple TV.'
	String get footer => 'Not AirPlay: Pleya on the Apple TV plays it by itself. Not listed? Open Pleya on the Apple TV.';

	/// en: 'No Apple TV found'
	String get noneFoundTitle => 'No Apple TV found';

	/// en: 'An Apple TV cannot open Pleya by itself. Open Pleya on your Apple TV and make sure both are on the same Wi-Fi network.'
	String get noneFound => 'An Apple TV cannot open Pleya by itself. Open Pleya on your Apple TV and make sure both are on the same Wi-Fi network.';

	/// en: 'Search again'
	String get searchAgain => 'Search again';

	/// en: '$name did not start'
	String failedTitle({required Object name}) => '${name} did not start';

	/// en: 'You keep watching here'
	String get failedBody => 'You keep watching here';

	/// en: 'Playing on $name'
	String playingOn({required Object name}) => 'Playing on ${name}';

	/// en: 'Continue with the remote of your Apple TV'
	String get playingOnBody => 'Continue with the remote of your Apple TV';

	/// en: 'Handed over from $from'
	String received({required Object from}) => 'Handed over from ${from}';

	/// en: '$title · continues from $time'
	String receivedBody({required Object title, required Object time}) => '${title} · continues from ${time}';

	/// en: 'Continue watching on'
	String get continueOn => 'Continue watching on';

	/// en: 'Pleya open'
	String get phoneReady => 'Pleya open';

	/// en: 'Looking for iPhone and iPad…'
	String get searchingPhones => 'Looking for iPhone and iPad…';

	/// en: 'Starting on $name…'
	String startingOn({required Object name}) => 'Starting on ${name}…';

	/// en: '$name switches to the $profile profile…'
	String switchingOn({required Object name, required Object profile}) => '${name} switches to the ${profile} profile…';

	/// en: 'Enter the PIN on $name'
	String switchingPinOn({required Object name}) => 'Enter the PIN on ${name}';

	/// en: 'Uses another profile. Pick your profile on $name and try again.'
	String wrongProfileOn({required Object name}) => 'Uses another profile. Pick your profile on ${name} and try again.';

	/// en: 'PIN not entered on $name. It keeps playing here.'
	String pinNotEnteredOn({required Object name}) => 'PIN not entered on ${name}. It keeps playing here.';

	/// en: 'No iPhone or iPad found'
	String get noPhoneTitle => 'No iPhone or iPad found';

	/// en: 'An Apple TV cannot open Pleya on your iPhone by itself. Open Pleya on your iPhone or iPad on the same Wi-Fi network.'
	String get noPhone => 'An Apple TV cannot open Pleya on your iPhone by itself. Open Pleya on your iPhone or iPad on the same Wi-Fi network.';

	/// en: 'This Apple TV cannot be found on your network right now. Check that Companion Remote Server is on in Settings and that your server is connected, then search again in a minute.'
	String get noPhoneHostDown => 'This Apple TV cannot be found on your network right now. Check that Companion Remote Server is on in Settings and that your server is connected, then search again in a minute.';

	/// en: 'Continue from $time'
	String resumeAt({required Object time}) => 'Continue from ${time}';

	/// en: 'Pick it up on your iPhone or iPad'
	String get playingOnPhoneBody => 'Pick it up on your iPhone or iPad';
}

// Path: flyFollow
class TranslationsFlyFollowEn {
	TranslationsFlyFollowEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Playing on $name'
	String playingOn({required Object name}) => 'Playing on ${name}';

	/// en: 'at $time'
	String at({required Object time}) => 'at ${time}';

	/// en: 'Take along'
	String get take => 'Take along';

	/// en: 'Can't be taken along: a local folder, Pleya Share or live TV'
	String get unsupported => 'Can\'t be taken along: a local folder, Pleya Share or live TV';

	/// en: 'Watch Together is already running on $name'
	String busy({required Object name}) => 'Watch Together is already running on ${name}';

	/// en: 'Watch Together is already running'
	String get busyHere => 'Watch Together is already running';

	/// en: 'This profile can't reach the server of this title'
	String get unreachable => 'This profile can\'t reach the server of this title';

	/// en: 'Taking along didn't work'
	String get failedTitle => 'Taking along didn\'t work';

	/// en: '$name keeps playing'
	String failedBody({required Object name}) => '${name} keeps playing';

	/// en: 'In sync with $name'
	String syncedWith({required Object name}) => 'In sync with ${name}';

	/// en: 'Sound on'
	String get soundOn => 'Sound on';

	/// en: '$name stopped'
	String tvStopped({required Object name}) => '${name} stopped';

	/// en: 'Watching along has ended'
	String get tvStoppedBody => 'Watching along has ended';

	/// en: '$name is watching along'
	String watchingAlong({required Object name}) => '${name} is watching along';

	/// en: 'In sync · pausing and seeking apply to both'
	String get watchingAlongBody => 'In sync · pausing and seeking apply to both';

	/// en: 'Watching along with $from'
	String received({required Object from}) => 'Watching along with ${from}';

	/// en: '$name · Pleya open'
	String deviceReady({required Object name}) => '${name} · Pleya open';

	/// en: 'Move'
	String get move => 'Move';

	/// en: 'Continue on the $device, the Apple TV stops'
	String moveSubtitle({required Object device}) => 'Continue on the ${device}, the Apple TV stops';

	/// en: 'The Apple TV plays on, the $device watches along in sync'
	String followSubtitle({required Object device}) => 'The Apple TV plays on, the ${device} watches along in sync';

	/// en: 'Taking along to $name…'
	String followingOn({required Object name}) => 'Taking along to ${name}…';

	/// en: 'Take along starts on the $device without sound. Pausing and seeking work on both screens. If the $device locks or you close it, the Apple TV plays on.'
	String side({required Object device}) => 'Take along starts on the ${device} without sound. Pausing and seeking work on both screens. If the ${device} locks or you close it, the Apple TV plays on.';

	/// en: 'Watch Together is already running on this phone'
	String get busyPhone => 'Watch Together is already running on this phone';
}

// Path: localLibrary
class TranslationsLocalLibraryEn {
	TranslationsLocalLibraryEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Connect to the server or download this video to play.'
	String get playbackUnavailable => 'Connect to the server or download this video to play.';

	/// en: 'Local library'
	String get title => 'Local library';

	/// en: 'Store library in advance'
	String get enable => 'Store library in advance';

	/// en: 'Keep metadata and posters for all your libraries on this device. The first download can take time and use substantial storage. Videos are not downloaded.'
	String get description => 'Keep metadata and posters for all your libraries on this device. The first download can take time and use substantial storage. Videos are not downloaded.';

	/// en: 'Only on Wi-Fi'
	String get wifiOnly => 'Only on Wi-Fi';

	/// en: 'Pause prefetch on mobile data. Turn off to also allow mobile data.'
	String get wifiDescription => 'Pause prefetch on mobile data. Turn off to also allow mobile data.';

	/// en: 'Status'
	String get status => 'Status';

	/// en: 'Prefetch is off. Previously stored content remains available.'
	String get disabled => 'Prefetch is off. Previously stored content remains available.';

	/// en: 'Fetching metadata and posters…'
	String get syncing => 'Fetching metadata and posters…';

	/// en: 'Local library is up to date'
	String get ready => 'Local library is up to date';

	/// en: 'Waiting for Wi-Fi'
	String get wifi => 'Waiting for Wi-Fi';

	/// en: 'Offline · showing stored content'
	String get offline => 'Offline · showing stored content';

	/// en: 'Paused · not enough free storage. Nothing has been deleted.'
	String get storage => 'Paused · not enough free storage. Nothing has been deleted.';

	/// en: 'Paused · available storage could not be checked'
	String get storageUnavailable => 'Paused · available storage could not be checked';

	/// en: 'Paused · resumes when Pleya is active'
	String get paused => 'Paused · resumes when Pleya is active';

	/// en: 'Sync incomplete · previously stored content has been kept'
	String get error => 'Sync incomplete · previously stored content has been kept';

	/// en: '$count items processed'
	String progress({required Object count}) => '${count} items processed';

	/// en: 'Storage used'
	String get usage => 'Storage used';

	/// en: 'Last successful scan'
	String get lastSync => 'Last successful scan';

	/// en: 'Not yet completed'
	String get never => 'Not yet completed';

	/// en: 'Update now'
	String get syncNow => 'Update now';

	/// en: 'Clear local library'
	String get clear => 'Clear local library';

	/// en: 'Remove locally stored library metadata and posters for this profile? Server content and downloaded videos are kept.'
	String get clearMessage => 'Remove locally stored library metadata and posters for this profile? Server content and downloaded videos are kept.';

	/// en: 'Local library cleared'
	String get afterClear => 'Local library cleared';

	/// en: 'Keep prefetch off, or fetch your library again? Your network preference still applies.'
	String get chooseAfterClear => 'Keep prefetch off, or fetch your library again? Your network preference still applies.';

	/// en: 'Turn prefetch off'
	String get keepOff => 'Turn prefetch off';

	/// en: 'Fetch library again'
	String get refill => 'Fetch library again';
}

// Path: settingsStudio
class TranslationsSettingsStudioEn {
	TranslationsSettingsStudioEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'For you'
	String get forYou => 'For you';

	/// en: 'Connections and profiles'
	String get connectionsAndProfiles => 'Connections and profiles';

	/// en: 'System'
	String get system => 'System';

	/// en: 'Integrations'
	String get integrations => 'Integrations';

	/// en: 'Library & Home'
	String get libraryAndHome => 'Library & Home';

	/// en: 'Personal'
	String get personal => 'Personal';

	/// en: 'Make Pleya entirely yours.'
	String get mainTagline => 'Make Pleya entirely yours.';

	/// en: 'Your viewing experience, down to the detail.'
	String get tvTagline => 'Your viewing experience, down to the detail.';

	/// en: 'This is how your Pleya looks'
	String get appearanceHeadline => 'This is how your Pleya looks';

	/// en: 'Live preview'
	String get livePreview => 'Live preview';

	/// en: 'Your library'
	String get yourLibrary => 'Your library';

	/// en: 'View preview'
	String get viewPreview => 'View preview';

	/// en: 'Playback experience'
	String get playbackExperience => 'Playback experience';

	/// en: 'Your watchlist'
	String get yourWatchlist => 'Your watchlist';

	/// en: 'Your content'
	String get yourContent => 'Your content';

	/// en: 'Light mode'
	String get lightMode => 'Light mode';

	/// en: 'Dark mode'
	String get darkMode => 'Dark mode';

	/// en: 'OLED mode'
	String get oledMode => 'OLED mode';

	/// en: 'System mode'
	String get systemMode => 'System mode';

	/// en: 'Poster view'
	String get posterView => 'Poster view';

	/// en: 'List view'
	String get listView => 'List view';

	/// en: 'Libraries'
	String get libraries => 'Libraries';

	/// en: 'Servers and sources'
	String get serversAndSources => 'Servers and sources';

	/// en: 'Content and window'
	String get contentAndWindow => 'Content and window';

	/// en: 'Quality'
	String get quality => 'Quality';

	/// en: 'Maintenance'
	String get maintenance => 'Maintenance';

	/// en: '${value} of 5'
	String densityValue({required Object value}) => '${value} of 5';

	/// en: 'Existing sources'
	String get existingSources => 'Existing sources';

	/// en: 'Preferred audio language'
	String get preferredAudio => 'Preferred audio language';

	/// en: 'Preferred subtitle language'
	String get preferredSubtitles => 'Preferred subtitle language';

	/// en: 'Subtitles always / foreign language / never'
	String get subtitleWhen => 'Subtitles always / foreign language / never';

	/// en: 'Drag rows into order'
	String get reorderRows => 'Drag rows into order';

	/// en: 'Show or hide a row'
	String get rowVisibility => 'Show or hide a row';

	/// en: 'Add your own row'
	String get addOwnRow => 'Add your own row';

	/// en: 'Remove your own row'
	String get removeOwnRow => 'Remove your own row';

	/// en: 'Which row?'
	String get chooseRowToRemove => 'Which row?';

	/// en: 'Manage hidden Continue Watching'
	String get hiddenContinueWatching => 'Manage hidden Continue Watching';

	/// en: 'Storage'
	String get storage => 'Storage';

	/// en: 'Manage Plex servers'
	String get managePlex => 'Manage Plex servers';

	/// en: 'Manage Jellyfin sources'
	String get manageJellyfin => 'Manage Jellyfin sources';

	/// en: 'Manage Emby sources'
	String get manageEmby => 'Manage Emby sources';

	/// en: 'Manage Pleya Server sources'
	String get managePleyaServer => 'Manage Pleya Server sources';

	/// en: 'Disconnect or remove a source'
	String get removeSource => 'Disconnect or remove a source';

	/// en: 'Link a Plex account'
	String get linkPlex => 'Link a Plex account';

	/// en: 'Add Jellyfin'
	String get addJellyfin => 'Add Jellyfin';

	/// en: 'Add Emby'
	String get addEmby => 'Add Emby';

	/// en: 'Add Pleya Server'
	String get addPleyaServer => 'Add Pleya Server';

	/// en: 'Menu: back · Select: open or switch'
	String get tvFooterHint => 'Menu: back · Select: open or switch';

	/// en: 'Video'
	String get video => 'Video';

	/// en: 'Controls'
	String get controls => 'Controls';

	/// en: 'Diagnostics'
	String get diagnostics => 'Diagnostics';

	/// en: 'Active profile'
	String get activeProfile => 'Active profile';
}

// Path: seerrIssues
class TranslationsSeerrIssuesEn {
	TranslationsSeerrIssuesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Reports'
	String get title => 'Reports';

	/// en: 'Problems reported with films and series'
	String get subtitle => 'Problems reported with films and series';

	/// en: 'Open'
	String get open => 'Open';

	/// en: 'Resolved'
	String get resolved => 'Resolved';

	/// en: 'My reports'
	String get mine => 'My reports';

	/// en: 'No reports in this view.'
	String get empty => 'No reports in this view.';

	/// en: 'Load more'
	String get loadMore => 'Load more';

	/// en: 'Video'
	String get video => 'Video';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'Subtitles'
	String get subtitles => 'Subtitles';

	/// en: 'Other'
	String get other => 'Other';

	/// en: 'Season $number'
	String seasonNumber({required Object number}) => 'Season ${number}';

	/// en: 'Episode $number'
	String episodeNumber({required Object number}) => 'Episode ${number}';

	/// en: 'Report #$number'
	String number({required Object number}) => 'Report #${number}';

	/// en: 'Unknown user'
	String get unknownAuthor => 'Unknown user';

	/// en: 'Write a reply'
	String get reply => 'Write a reply';

	/// en: 'Post reply'
	String get sendReply => 'Post reply';

	/// en: 'Mark as resolved'
	String get resolve => 'Mark as resolved';

	/// en: 'Reopen report'
	String get reopen => 'Reopen report';

	/// en: 'Reports are unavailable for this account.'
	String get unavailable => 'Reports are unavailable for this account.';

	/// en: 'This server does not support reports.'
	String get serverUnsupported => 'This server does not support reports.';

	/// en: 'Could not load reports from Seerr.'
	String get loadFailed => 'Could not load reports from Seerr.';

	/// en: 'Seerr did not confirm your change. Check the conversation before trying again.'
	String get changeUnconfirmed => 'Seerr did not confirm your change. Check the conversation before trying again.';

	/// en: 'Quick replies'
	String get quickReplies => 'Quick replies';

	/// en: 'Looking into it'
	String get quickLooking => 'Looking into it';

	/// en: 'I've requested a new version'
	String get quickNewVersion => 'I\'ve requested a new version';

	/// en: 'Fixed, please try again'
	String get quickFixed => 'Fixed, please try again';

	/// en: 'open'
	String get tileOpen => 'open';

	/// en: 'resolved'
	String get tileResolved => 'resolved';
}

// Path: pleyaNotifications
class TranslationsPleyaNotificationsEn {
	TranslationsPleyaNotificationsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Push on this device'
	String get pushTitle => 'Push on this device';

	/// en: 'Receive new library additions from your own Pleya Server, even when Pleya is closed. iOS asks for permission the first time you turn a category on.'
	String get pushExplanation => 'Receive new library additions from your own Pleya Server, even when Pleya is closed. iOS asks for permission the first time you turn a category on.';

	/// en: 'On this device, push from this server goes to one account. It now goes to $name; turning it on here turns it off there.'
	String pushOneAccount({required Object name}) => 'On this device, push from this server goes to one account. It now goes to ${name}; turning it on here turns it off there.';

	/// en: 'Changes will take effect when this device can reach the server again.'
	String get pushOffline => 'Changes will take effect when this device can reach the server again.';

	/// en: 'Push preferences could not be confirmed. Check iOS notification permission and try again.'
	String get pushPending => 'Push preferences could not be confirmed. Check iOS notification permission and try again.';

	/// en: 'Notifications'
	String get title => 'Notifications';

	/// en: 'Choose which updates to receive'
	String get subtitle => 'Choose which updates to receive';

	/// en: 'Notification preferences'
	String get settings => 'Notification preferences';

	/// en: 'Enable in-app notifications'
	String get enable => 'Enable in-app notifications';

	/// en: 'Choose which updates to show in Pleya. All categories start turned off.'
	String get explanation => 'Choose which updates to show in Pleya. All categories start turned off.';

	/// en: 'Notifications are off. Choose which updates to receive in preferences.'
	String get disabled => 'Notifications are off. Choose which updates to receive in preferences.';

	/// en: 'No new updates.'
	String get empty => 'No new updates.';

	/// en: 'My request updates'
	String get requests => 'My request updates';

	/// en: 'My report updates'
	String get reports => 'My report updates';

	/// en: 'New films in my libraries'
	String get movies => 'New films in my libraries';

	/// en: 'New episodes in my libraries'
	String get episodes => 'New episodes in my libraries';

	/// en: 'Release dates for followed films and series'
	String get releases => 'Release dates for followed films and series';

	/// en: 'New Pleya versions'
	String get app => 'New Pleya versions';

	/// en: 'New requests to review'
	String get manageRequests => 'New requests to review';

	/// en: 'Manage requests'
	String get manageRequestsTitle => 'Manage requests';

	/// en: 'New reports from users'
	String get manageReports => 'New reports from users';

	/// en: 'Pleya $version is available'
	String version({required Object version}) => 'Pleya ${version} is available';

	/// en: 'Some updates could not be loaded.'
	String get loadPartial => 'Some updates could not be loaded.';

	/// en: 'Your preferences could not be saved.'
	String get saveFailed => 'Your preferences could not be saved.';
}

// Path: settings.displayMaxResolutionOptions
class TranslationsSettingsDisplayMaxResolutionOptionsEn {
	TranslationsSettingsDisplayMaxResolutionOptionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Auto'
	String get auto => 'Auto';

	/// en: '1080p'
	String get hd1080 => '1080p';

	/// en: '4K'
	String get uhd2160 => '4K';
}

// Path: settings.displayMaxResolutionOptionDescriptions
class TranslationsSettingsDisplayMaxResolutionOptionDescriptionsEn {
	TranslationsSettingsDisplayMaxResolutionOptionDescriptionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Follow the display where the app can read it'
	String get auto => 'Follow the display where the app can read it';

	/// en: 'Never ask for more than 1920x1080'
	String get hd1080 => 'Never ask for more than 1920x1080';

	/// en: 'Never ask for more than 3840x2160'
	String get uhd2160 => 'Never ask for more than 3840x2160';
}

// Path: search.filters
class TranslationsSearchFiltersEn {
	TranslationsSearchFiltersEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'All'
	String get all => 'All';

	/// en: 'Movies'
	String get movies => 'Movies';

	/// en: 'Shows'
	String get shows => 'Shows';

	/// en: 'Episodes'
	String get episodes => 'Episodes';

	/// en: 'People'
	String get people => 'People';

	/// en: 'Other'
	String get other => 'Other';
}

// Path: hotkeys.actions
class TranslationsHotkeysActionsEn {
	TranslationsHotkeysActionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Play/Pause'
	String get playPause => 'Play/Pause';

	/// en: 'Volume Up'
	String get volumeUp => 'Volume Up';

	/// en: 'Volume Down'
	String get volumeDown => 'Volume Down';

	/// en: 'Seek Forward (${seconds}s)'
	String seekForward({required Object seconds}) => 'Seek Forward (${seconds}s)';

	/// en: 'Seek Backward (${seconds}s)'
	String seekBackward({required Object seconds}) => 'Seek Backward (${seconds}s)';

	/// en: 'Toggle Fullscreen'
	String get fullscreenToggle => 'Toggle Fullscreen';

	/// en: 'Toggle Mute'
	String get muteToggle => 'Toggle Mute';

	/// en: 'Toggle Subtitles'
	String get subtitleToggle => 'Toggle Subtitles';

	/// en: 'Next Audio Track'
	String get audioTrackNext => 'Next Audio Track';

	/// en: 'Next Subtitle Track'
	String get subtitleTrackNext => 'Next Subtitle Track';

	/// en: 'Next Chapter'
	String get chapterNext => 'Next Chapter';

	/// en: 'Previous Chapter'
	String get chapterPrevious => 'Previous Chapter';

	/// en: 'Next Episode'
	String get episodeNext => 'Next Episode';

	/// en: 'Previous Episode'
	String get episodePrevious => 'Previous Episode';

	/// en: 'Increase Speed'
	String get speedIncrease => 'Increase Speed';

	/// en: 'Decrease Speed'
	String get speedDecrease => 'Decrease Speed';

	/// en: 'Reset Speed'
	String get speedReset => 'Reset Speed';

	/// en: 'Zoom In'
	String get zoomIn => 'Zoom In';

	/// en: 'Zoom Out'
	String get zoomOut => 'Zoom Out';

	/// en: 'Reset Zoom'
	String get zoomReset => 'Reset Zoom';

	/// en: 'Seek to Next Subtitle'
	String get subSeekNext => 'Seek to Next Subtitle';

	/// en: 'Seek to Previous Subtitle'
	String get subSeekPrev => 'Seek to Previous Subtitle';

	/// en: 'Toggle Shaders'
	String get shaderToggle => 'Toggle Shaders';

	/// en: 'Skip Intro/Credits'
	String get skipMarker => 'Skip Intro/Credits';

	/// en: 'Take Screenshot'
	String get screenshot => 'Take Screenshot';
}

// Path: videoControls.tracksPanel
class TranslationsVideoControlsTracksPanelEn {
	TranslationsVideoControlsTracksPanelEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Audio, subtitles and quality'
	String get button => 'Audio, subtitles and quality';

	/// en: 'Size'
	String get size => 'Size';

	/// en: 'Extra small'
	String get sizeExtraSmall => 'Extra small';

	/// en: 'Small'
	String get sizeSmall => 'Small';

	/// en: 'Medium'
	String get sizeMedium => 'Medium';

	/// en: 'Large'
	String get sizeLarge => 'Large';

	/// en: 'Extra large'
	String get sizeExtraLarge => 'Extra large';

	/// en: 'Delay'
	String get delay => 'Delay';

	/// en: 'This source only plays in original quality'
	String get originalOnly => 'This source only plays in original quality';

	/// en: 'Loading tracks'
	String get loading => 'Loading tracks';
}

// Path: videoControls.tvPanel
class TranslationsVideoControlsTvPanelEn {
	TranslationsVideoControlsTvPanelEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Information'
	String get information => 'Information';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'Tracks'
	String get tracks => 'Tracks';

	/// en: 'Options'
	String get options => 'Options';

	/// en: 'More…'
	String get more => 'More…';

	/// en: 'Video'
	String get video => 'Video';

	/// en: 'Display'
	String get display => 'Display';

	/// en: 'Playback'
	String get playback => 'Playback';

	/// en: 'Output'
	String get output => 'Output';

	/// en: 'Style and timing'
	String get styleAndTiming => 'Style and timing';

	/// en: 'Volume boost'
	String get volumeBoost => 'Volume boost';

	/// en: 'For quiet titles; boosts Pleya's own sound'
	String get volumeBoostHint => 'For quiet titles; boosts Pleya\'s own sound';

	/// en: '+${percent}%'
	String volumeBoostStep({required Object percent}) => '+${percent}%';

	/// en: 'Paused'
	String get paused => 'Paused';

	/// en: 'Dolby passthrough is running; your receiver sets the level'
	String get passthroughSetsLevel => 'Dolby passthrough is running; your receiver sets the level';

	/// en: '${current} of ${total}'
	String chaptersOf({required Object current, required Object total}) => '${current} of ${total}';

	/// en: 'Text size'
	String get textSize => 'Text size';

	/// en: 'Visible in the picture right away'
	String get textSizeHint => 'Visible in the picture right away';

	/// en: 'Extra small'
	String get textSizeExtraSmall => 'Extra small';

	/// en: 'Small'
	String get textSizeSmall => 'Small';

	/// en: 'Normal'
	String get textSizeNormal => 'Normal';

	/// en: 'Large'
	String get textSizeLarge => 'Large';

	/// en: 'Extra large'
	String get textSizeExtraLarge => 'Extra large';

	/// en: 'Background'
	String get background => 'Background';

	/// en: 'Black box behind the text'
	String get backgroundHint => 'Black box behind the text';

	/// en: 'All style settings'
	String get allStyleSettings => 'All style settings';

	/// en: 'My Pleya ▸ Settings ▸ Subtitle style · colour, border, position, bold'
	String get allStyleSettingsPath => 'My Pleya ▸ Settings ▸ Subtitle style · colour, border, position, bold';

	/// en: 'Offset'
	String get offset => 'Offset';

	/// en: 'Left and right 100 ms per step · hold to keep stepping'
	String get syncStepHint => 'Left and right 100 ms per step · hold to keep stepping';

	/// en: 'Stays for every title until you reset it'
	String get syncKeepsForAllTitles => 'Stays for every title until you reset it';

	/// en: 'Choosing applies right away · Select opens a value row · Menu closes the panel'
	String get hint => 'Choosing applies right away · Select opens a value row · Menu closes the panel';

	/// en: 'Left and right step the value · Select or Menu is done'
	String get hintValueRow => 'Left and right step the value · Select or Menu is done';

	/// en: 'Menu goes back'
	String get hintBack => 'Menu goes back';

	/// en: 'Sleep timer running'
	String get sleepActive => 'Sleep timer running';

	/// en: 'Pauses at ${time} · ${remaining} left'
	String sleepActiveHint({required Object time, required Object remaining}) => 'Pauses at ${time} · ${remaining} left';

	/// en: 'After a time'
	String get sleepAfter => 'After a time';

	/// en: 'End of the next episode'
	String get sleepEndOfNextEpisode => 'End of the next episode';

	/// en: 'None'
	String get shadersNone => 'None';
}

// Path: videoControls.pipErrors
class TranslationsVideoControlsPipErrorsEn {
	TranslationsVideoControlsPipErrorsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Requires Android 8.0 or newer'
	String get androidVersion => 'Requires Android 8.0 or newer';

	/// en: 'Requires iOS 15.0 or newer'
	String get iosVersion => 'Requires iOS 15.0 or newer';

	/// en: 'Picture-in-picture is disabled. Enable it in system settings.'
	String get permissionDisabled => 'Picture-in-picture is disabled. Enable it in system settings.';

	/// en: 'Device doesn't support picture-in-picture mode'
	String get notSupported => 'Device doesn\'t support picture-in-picture mode';

	/// en: 'Failed to switch video output for picture-in-picture'
	String get voSwitchFailed => 'Failed to switch video output for picture-in-picture';

	/// en: 'Picture-in-picture failed to start'
	String get failed => 'Picture-in-picture failed to start';

	/// en: 'An error occurred'
	String get unknown => 'An error occurred';
}

// Path: discover.watchedAgo
class TranslationsDiscoverWatchedAgoEn {
	TranslationsDiscoverWatchedAgoEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'today'
	String get today => 'today';

	/// en: 'yesterday'
	String get yesterday => 'yesterday';

	/// en: '${count} days ago'
	String days({required Object count}) => '${count} days ago';

	/// en: '${count} weeks ago'
	String weeks({required Object count}) => '${count} weeks ago';

	/// en: '${count} months ago'
	String months({required Object count}) => '${count} months ago';
}

// Path: libraries.tabs
class TranslationsLibrariesTabsEn {
	TranslationsLibrariesTabsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Recommended'
	String get recommended => 'Recommended';

	/// en: 'Browse'
	String get browse => 'Browse';

	/// en: 'Collections'
	String get collections => 'Collections';

	/// en: 'Playlists'
	String get playlists => 'Playlists';
}

// Path: libraries.groupings
class TranslationsLibrariesGroupingsEn {
	TranslationsLibrariesGroupingsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Grouping'
	String get title => 'Grouping';

	/// en: 'All'
	String get all => 'All';

	/// en: 'Movies'
	String get movies => 'Movies';

	/// en: 'TV Shows'
	String get shows => 'TV Shows';

	/// en: 'Seasons'
	String get seasons => 'Seasons';

	/// en: 'Episodes'
	String get episodes => 'Episodes';

	/// en: 'Folders'
	String get folders => 'Folders';
}

// Path: libraries.filterCategories
class TranslationsLibrariesFilterCategoriesEn {
	TranslationsLibrariesFilterCategoriesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Genre'
	String get genre => 'Genre';

	/// en: 'Audio language'
	String get audioLanguage => 'Audio language';

	/// en: 'Year'
	String get year => 'Year';

	/// en: 'Content Rating'
	String get contentRating => 'Content Rating';

	/// en: 'Tag'
	String get tag => 'Tag';

	/// en: 'Unwatched'
	String get unwatched => 'Unwatched';

	/// en: 'Resolution'
	String get resolution => 'Resolution';
}

// Path: libraries.sortLabels
class TranslationsLibrariesSortLabelsEn {
	TranslationsLibrariesSortLabelsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Title'
	String get title => 'Title';

	/// en: 'Date Added'
	String get dateAdded => 'Date Added';

	/// en: 'Release Date'
	String get releaseDate => 'Release Date';

	/// en: 'Rating'
	String get rating => 'Rating';

	/// en: 'Community Rating'
	String get communityRating => 'Community Rating';

	/// en: 'Critic Rating'
	String get criticRating => 'Critic Rating';

	/// en: 'User Rating'
	String get userRating => 'User Rating';

	/// en: 'Last Played'
	String get lastPlayed => 'Last Played';

	/// en: 'Date Played'
	String get datePlayed => 'Date Played';

	/// en: 'Play Count'
	String get playCount => 'Play Count';

	/// en: 'Production Year'
	String get productionYear => 'Production Year';

	/// en: 'Runtime'
	String get runtime => 'Runtime';

	/// en: 'Official Rating'
	String get officialRating => 'Official Rating';

	/// en: 'Premiere Date'
	String get premiereDate => 'Premiere Date';

	/// en: 'Start Date'
	String get startDate => 'Start Date';

	/// en: 'Air Time'
	String get airTime => 'Air Time';

	/// en: 'Studio'
	String get studio => 'Studio';

	/// en: 'Random'
	String get random => 'Random';

	/// en: 'Date Shared'
	String get dateShared => 'Date Shared';

	/// en: 'Latest Episode Air Date'
	String get latestEpisodeAirDate => 'Latest Episode Air Date';

	/// en: 'Last Episode Date Added'
	String get lastEpisodeDateAdded => 'Last Episode Date Added';
}

// Path: watchlist.rail
class TranslationsWatchlistRailEn {
	TranslationsWatchlistRailEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Type'
	String get kind => 'Type';

	/// en: 'Availability'
	String get availability => 'Availability';
}

// Path: companionRemote.session
class TranslationsCompanionRemoteSessionEn {
	TranslationsCompanionRemoteSessionEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Starting remote server...'
	String get startingServer => 'Starting remote server...';

	/// en: 'Failed to start remote server:'
	String get failedToCreate => 'Failed to start remote server:';

	/// en: 'Host Address'
	String get hostAddress => 'Host Address';

	/// en: 'Connected'
	String get connected => 'Connected';

	/// en: 'Remote server active'
	String get serverRunning => 'Remote server active';

	/// en: 'Remote server stopped'
	String get serverStopped => 'Remote server stopped';

	/// en: 'Mobile devices on your network can connect to this app'
	String get serverRunningDescription => 'Mobile devices on your network can connect to this app';

	/// en: 'Start the server to allow mobile devices to connect'
	String get serverStoppedDescription => 'Start the server to allow mobile devices to connect';

	/// en: 'Use your mobile device to control this app'
	String get usePhoneToControl => 'Use your mobile device to control this app';

	/// en: 'Start Server'
	String get startServer => 'Start Server';

	/// en: 'Stop Server'
	String get stopServer => 'Stop Server';

	/// en: 'Minimize'
	String get minimize => 'Minimize';
}

// Path: companionRemote.pairing
class TranslationsCompanionRemotePairingEn {
	TranslationsCompanionRemotePairingEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pleya devices with the same Plex, Jellyfin or Pleya Server account appear here'
	String get discoveryDescription => 'Pleya devices with the same Plex, Jellyfin or Pleya Server account appear here';

	/// en: '192.168.1.100:48632'
	String get hostAddressHint => '192.168.1.100:48632';

	/// en: 'Connecting...'
	String get connecting => 'Connecting...';

	/// en: 'Looking for devices...'
	String get searchingForDevices => 'Looking for devices...';

	/// en: 'No devices found on your network'
	String get noDevicesFound => 'No devices found on your network';

	/// en: 'Open Pleya on an Apple TV or computer and use the same WiFi'
	String get noDevicesHint => 'Open Pleya on an Apple TV or computer and use the same WiFi';

	/// en: 'Available Devices'
	String get availableDevices => 'Available Devices';

	/// en: 'Manual Connection'
	String get manualConnection => 'Manual Connection';

	/// en: 'Couldn't start a secure connection. This profile needs a Plex, Jellyfin or Pleya Server account. A Pleya Server also has to be reachable.'
	String get cryptoInitFailed => 'Couldn\'t start a secure connection. This profile needs a Plex, Jellyfin or Pleya Server account. A Pleya Server also has to be reachable.';

	/// en: 'Please enter host address'
	String get validationHostRequired => 'Please enter host address';

	/// en: 'Format must be IP:port (e.g., 192.168.1.100:48632)'
	String get validationHostFormat => 'Format must be IP:port (e.g., 192.168.1.100:48632)';

	/// en: 'Connection timed out. Use the same network on both devices.'
	String get connectionTimedOut => 'Connection timed out. Use the same network on both devices.';

	/// en: 'Device not found. Make sure Pleya is running on the host.'
	String get sessionNotFound => 'Device not found. Make sure Pleya is running on the host.';

	/// en: 'Authentication failed. Use the same Plex, Jellyfin or Pleya Server account on both devices.'
	String get authFailed => 'Authentication failed. Use the same Plex, Jellyfin or Pleya Server account on both devices.';

	/// en: 'Failed to connect'
	String get failedToConnect => 'Failed to connect';
}

// Path: companionRemote.remote
class TranslationsCompanionRemoteRemoteEn {
	TranslationsCompanionRemoteRemoteEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Do you want to disconnect from the remote session?'
	String get disconnectConfirm => 'Do you want to disconnect from the remote session?';

	/// en: 'Reconnecting...'
	String get reconnecting => 'Reconnecting...';

	/// en: 'Attempt ${current} of 5'
	String attemptOf({required Object current}) => 'Attempt ${current} of 5';

	/// en: 'Retry Now'
	String get retryNow => 'Retry Now';

	/// en: 'Remote'
	String get tabRemote => 'Remote';

	/// en: 'Play'
	String get tabPlay => 'Play';

	/// en: 'More'
	String get tabMore => 'More';

	/// en: 'Menu'
	String get menu => 'Menu';

	/// en: 'Tab Navigation'
	String get tabNavigation => 'Tab Navigation';

	/// en: 'Discover'
	String get tabDiscover => 'Discover';

	/// en: 'Libraries'
	String get tabLibraries => 'Libraries';

	/// en: 'Search'
	String get tabSearch => 'Search';

	/// en: 'Downloads'
	String get tabDownloads => 'Downloads';

	/// en: 'Settings'
	String get tabSettings => 'Settings';

	/// en: 'Previous'
	String get previous => 'Previous';

	/// en: 'Play/Pause'
	String get playPause => 'Play/Pause';

	/// en: 'Next'
	String get next => 'Next';

	/// en: 'Seek Back'
	String get seekBack => 'Seek Back';

	/// en: 'Stop'
	String get stop => 'Stop';

	/// en: 'Seek Fwd'
	String get seekForward => 'Seek Fwd';

	/// en: 'Volume'
	String get volume => 'Volume';

	/// en: 'Down'
	String get volumeDown => 'Down';

	/// en: 'Up'
	String get volumeUp => 'Up';

	/// en: 'Fullscreen'
	String get fullscreen => 'Fullscreen';

	/// en: 'Subtitles'
	String get subtitles => 'Subtitles';

	/// en: 'Audio'
	String get audio => 'Audio';

	/// en: 'Search on desktop...'
	String get searchHint => 'Search on desktop...';
}

// Path: companionRemote.errors
class TranslationsCompanionRemoteErrorsEn {
	TranslationsCompanionRemoteErrorsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'No network interface found'
	String get noNetworkInterface => 'No network interface found';

	/// en: 'Authentication failed'
	String get authenticationFailed => 'Authentication failed';

	/// en: 'Timed out joining session'
	String get joinTimedOut => 'Timed out joining session';

	/// en: 'Failed to connect to any address'
	String get failedToConnectAnyAddress => 'Failed to connect to any address';

	/// en: 'Connection lost after ${attempts} attempts'
	String connectionLostAfterAttempts({required Object attempts}) => 'Connection lost after ${attempts} attempts';

	/// en: 'Connection lost'
	String get connectionLost => 'Connection lost';
}

// Path: videoSettings.audioOutputModes
class TranslationsVideoSettingsAudioOutputModesEn {
	TranslationsVideoSettingsAudioOutputModesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Auto'
	String get auto => 'Auto';

	/// en: 'Passthrough'
	String get passthrough => 'Passthrough';

	/// en: 'PCM (decode)'
	String get pcm => 'PCM (decode)';
}

// Path: videoSettings.audioOutputDecisions
class TranslationsVideoSettingsAudioOutputDecisionsEn {
	TranslationsVideoSettingsAudioOutputDecisionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Dolby bitstream'
	String get passthrough => 'Dolby bitstream';

	/// en: 'PCM multichannel'
	String get pcmMultichannel => 'PCM multichannel';

	/// en: 'PCM stereo'
	String get pcmStereo => 'PCM stereo';
}

// Path: videoSettings.audioOutputModeDescriptions
class TranslationsVideoSettingsAudioOutputModeDescriptionsEn {
	TranslationsVideoSettingsAudioOutputModeDescriptionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Widens to multichannel where the output allows it; never bitstreams'
	String get auto => 'Widens to multichannel where the output allows it; never bitstreams';

	/// en: 'Always send Dolby untouched to the receiver'
	String get passthrough => 'Always send Dolby untouched to the receiver';

	/// en: 'Always decode in the app'
	String get pcm => 'Always decode in the app';
}

// Path: videoSettings.audioOutputRendering
class TranslationsVideoSettingsAudioOutputRenderingEn {
	TranslationsVideoSettingsAudioOutputRenderingEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Stereo'
	String get monoStereo => 'Stereo';

	/// en: 'Surround'
	String get surround => 'Surround';

	/// en: 'Spatial Audio'
	String get spatialAudio => 'Spatial Audio';

	/// en: 'Dolby Audio'
	String get dolbyAudio => 'Dolby Audio';

	/// en: 'Dolby Atmos'
	String get dolbyAtmos => 'Dolby Atmos';
}

// Path: videoSettings.audioPriorities
class TranslationsVideoSettingsAudioPrioritiesEn {
	TranslationsVideoSettingsAudioPrioritiesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Even volume'
	String get evenVolume => 'Even volume';

	/// en: 'Original Dolby Atmos'
	String get originalDolby => 'Original Dolby Atmos';
}

// Path: seerr.cockpit
class TranslationsSeerrCockpitEn {
	TranslationsSeerrCockpitEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Waiting on you'
	String get waitingOnYou => 'Waiting on you';

	/// en: 'Waiting for approval'
	String get waitingForApproval => 'Waiting for approval';

	/// en: 'On the way'
	String get inProgress => 'On the way';

	/// en: 'Handled'
	String get handled => 'Handled';

	/// en: 'oldest first'
	String get oldestFirst => 'oldest first';

	/// en: 'waiting on you'
	String get tilePending => 'waiting on you';

	/// en: 'on the way'
	String get tileInProgress => 'on the way';

	/// en: 'open reports'
	String get tileIssues => 'open reports';

	/// en: 'Approve ${n}'
	String approveSelected({required Object n}) => 'Approve ${n}';

	/// en: '${n} approved'
	String approvedMany({required Object n}) => '${n} approved';

	/// en: '${ok} approved, ${failed} not'
	String approvedSome({required Object ok, required Object failed}) => '${ok} approved, ${failed} not';

	/// en: 'Swipe right to approve, left to decline'
	String get swipeHint => 'Swipe right to approve, left to decline';

	/// en: 'Decline this request?'
	String get declineConfirm => 'Decline this request?';

	/// en: 'Select ${title}'
	String select({required Object title}) => 'Select ${title}';

	/// en: '${n}d'
	String ageDays({required Object n}) => '${n}d';

	/// en: '${n}h'
	String ageHours({required Object n}) => '${n}h';

	/// en: '${n}m'
	String ageMinutes({required Object n}) => '${n}m';

	/// en: 'Seasons'
	String get factSeasons => 'Seasons';

	/// en: 'Quality'
	String get factQuality => 'Quality';

	/// en: 'Requested'
	String get factRequested => 'Requested';

	/// en: 'Already in Pleya'
	String get factInPleya => 'Already in Pleya';

	/// en: '${name}'s limit'
	String factLimit({required Object name}) => '${name}\'s limit';

	/// en: '${used} of ${limit} used'
	String limitUsed({required Object used, required Object limit}) => '${used} of ${limit} used';

	/// en: 'Standard'
	String get qualityStandard => 'Standard';

	/// en: 'Not yet'
	String get inPleyaNo => 'Not yet';

	/// en: 'Partly'
	String get inPleyaPartly => 'Partly';

	/// en: 'Yes'
	String get inPleyaYes => 'Yes';

	/// en: 'To check'
	String get toCheck => 'To check';
}

// Path: trackers.services
class TranslationsTrackersServicesEn {
	TranslationsTrackersServicesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'MyAnimeList'
	String get mal => 'MyAnimeList';

	/// en: 'AniList'
	String get anilist => 'AniList';

	/// en: 'Simkl'
	String get simkl => 'Simkl';
}

// Path: trackers.deviceCode
class TranslationsTrackersDeviceCodeEn {
	TranslationsTrackersDeviceCodeEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Activate Pleya on ${service}'
	String title({required Object service}) => 'Activate Pleya on ${service}';

	/// en: 'Visit ${url} and enter this code:'
	String body({required Object url}) => 'Visit ${url} and enter this code:';

	/// en: 'Open ${service} to activate'
	String openToActivate({required Object service}) => 'Open ${service} to activate';

	/// en: 'Waiting for authorization…'
	String get waitingForAuthorization => 'Waiting for authorization…';

	/// en: 'Code copied'
	String get codeCopied => 'Code copied';
}

// Path: trackers.oauthProxy
class TranslationsTrackersOauthProxyEn {
	TranslationsTrackersOauthProxyEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sign in to ${service}'
	String title({required Object service}) => 'Sign in to ${service}';

	/// en: 'Scan this QR code or open the URL on any device.'
	String get body => 'Scan this QR code or open the URL on any device.';

	/// en: 'Open ${service} to sign in'
	String openToSignIn({required Object service}) => 'Open ${service} to sign in';

	/// en: 'URL copied'
	String get urlCopied => 'URL copied';
}

// Path: trackers.libraryFilter
class TranslationsTrackersLibraryFilterEn {
	TranslationsTrackersLibraryFilterEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Library filter'
	String get title => 'Library filter';

	/// en: 'Syncing all libraries'
	String get subtitleAllSyncing => 'Syncing all libraries';

	/// en: 'Nothing syncing'
	String get subtitleNoneSyncing => 'Nothing syncing';

	/// en: '${count} blocked'
	String subtitleBlocked({required Object count}) => '${count} blocked';

	/// en: '${count} allowed'
	String subtitleAllowed({required Object count}) => '${count} allowed';

	/// en: 'Filter mode'
	String get mode => 'Filter mode';

	/// en: 'Blacklist'
	String get modeBlacklist => 'Blacklist';

	/// en: 'Whitelist'
	String get modeWhitelist => 'Whitelist';

	/// en: 'Sync every library except the ones checked below.'
	String get modeHintBlacklist => 'Sync every library except the ones checked below.';

	/// en: 'Sync only the libraries checked below.'
	String get modeHintWhitelist => 'Sync only the libraries checked below.';

	/// en: 'Libraries'
	String get libraries => 'Libraries';

	/// en: 'No libraries available'
	String get noLibraries => 'No libraries available';
}

// Path: unifiedCatalog.sort
class TranslationsUnifiedCatalogSortEn {
	TranslationsUnifiedCatalogSortEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sort'
	String get title => 'Sort';

	/// en: 'Title A–Z'
	String get titleAsc => 'Title A–Z';

	/// en: 'Title Z–A'
	String get titleDesc => 'Title Z–A';

	/// en: 'Recently added'
	String get recentlyAdded => 'Recently added';

	/// en: 'Oldest added'
	String get oldestAdded => 'Oldest added';

	/// en: 'Latest episode'
	String get latestEpisode => 'Latest episode';

	/// en: 'Newest release'
	String get newestRelease => 'Newest release';

	/// en: 'Oldest release'
	String get oldestRelease => 'Oldest release';

	/// en: 'Newest year'
	String get yearNewest => 'Newest year';

	/// en: 'Oldest year'
	String get yearOldest => 'Oldest year';

	/// en: 'Recently watched'
	String get recentlyWatched => 'Recently watched';

	late final TranslationsUnifiedCatalogSortFieldsEn fields = TranslationsUnifiedCatalogSortFieldsEn.internal(_root);

	/// en: 'Sort by'
	String get pageTitle => 'Sort by';
}

// Path: unifiedCatalog.rail
class TranslationsUnifiedCatalogRailEn {
	TranslationsUnifiedCatalogRailEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sources'
	String get sources => 'Sources';

	/// en: 'None'
	String get noFilters => 'None';

	/// en: '${count} active'
	String filtersActive({required Object count}) => '${count} active';
}

// Path: unifiedCatalog.filters
class TranslationsUnifiedCatalogFiltersEn {
	TranslationsUnifiedCatalogFiltersEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Filters'
	String get title => 'Filters';

	/// en: '${count} active'
	String activeCount({required Object count}) => '${count} active';

	/// en: 'Status'
	String get status => 'Status';

	/// en: 'Genre'
	String get genre => 'Genre';

	/// en: 'Year'
	String get year => 'Year';

	/// en: 'Age rating'
	String get contentRating => 'Age rating';

	/// en: 'Servers'
	String get servers => 'Servers';

	/// en: 'Libraries'
	String get libraries => 'Libraries';

	/// en: 'Apply'
	String get apply => 'Apply';

	/// en: 'Clear all'
	String get clearAll => 'Clear all';

	/// en: 'All'
	String get all => 'All';

	/// en: 'Unwatched'
	String get unwatched => 'Unwatched';

	/// en: 'In progress'
	String get inProgress => 'In progress';

	/// en: 'Watched'
	String get watched => 'Watched';

	/// en: 'Not available for the current sources'
	String get unsupported => 'Not available for the current sources';

	/// en: 'Some filters are unavailable for the selected sources'
	String get someUnavailable => 'Some filters are unavailable for the selected sources';

	/// en: 'Nothing to choose from'
	String get noValues => 'Nothing to choose from';

	/// en: 'Decade'
	String get decade => 'Decade';

	late final TranslationsUnifiedCatalogFiltersQuickEn quick = TranslationsUnifiedCatalogFiltersQuickEn.internal(_root);

	/// en: 'Filter by'
	String get pageTitle => 'Filter by';
}

// Path: unifiedCatalog.states
class TranslationsUnifiedCatalogStatesEn {
	TranslationsUnifiedCatalogStatesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This catalog is empty'
	String get emptyTitle => 'This catalog is empty';

	/// en: 'No visible library holds anything for this page.'
	String get emptyBody => 'No visible library holds anything for this page.';

	/// en: 'Nothing matches these filters'
	String get filterEmptyTitle => 'Nothing matches these filters';

	/// en: 'Clear a filter to see more titles.'
	String get filterEmptyBody => 'Clear a filter to see more titles.';

	/// en: 'Clear filters'
	String get clearFilters => 'Clear filters';

	/// en: 'The catalog could not be loaded'
	String get errorTitle => 'The catalog could not be loaded';

	/// en: 'No server answered. Check your connection and try again.'
	String get errorBody => 'No server answered. Check your connection and try again.';

	/// en: '1 library did not answer'
	String get partialOne => '1 library did not answer';

	/// en: '${count} libraries did not answer'
	String partialMany({required Object count}) => '${count} libraries did not answer';
}

// Path: unifiedCatalog.semantics
class TranslationsUnifiedCatalogSemanticsEn {
	TranslationsUnifiedCatalogSemanticsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Watched'
	String get watched => 'Watched';

	/// en: 'In progress'
	String get inProgress => 'In progress';

	/// en: 'Loading more titles'
	String get loadingMore => 'Loading more titles';
}

// Path: unifiedCatalog.discovery
class TranslationsUnifiedCatalogDiscoveryEn {
	TranslationsUnifiedCatalogDiscoveryEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'All movies'
	String get allMovies => 'All movies';

	/// en: 'All series'
	String get allSeries => 'All series';

	/// en: 'S${season} E${episode}'
	String episodeLabel({required Object season, required Object episode}) => 'S${season} E${episode}';

	/// en: 'Some sources did not answer'
	String get partial => 'Some sources did not answer';

	/// en: 'Nothing to discover yet'
	String get emptyTitle => 'Nothing to discover yet';

	/// en: 'No visible library has anything to show here.'
	String get emptyBody => 'No visible library has anything to show here.';

	late final TranslationsUnifiedCatalogDiscoverySemanticsEn semantics = TranslationsUnifiedCatalogDiscoverySemanticsEn.internal(_root);
}

// Path: unifiedCatalog.home
class TranslationsUnifiedCatalogHomeEn {
	TranslationsUnifiedCatalogHomeEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Featured'
	String get featured => 'Featured';
}

// Path: unifiedCatalog.homeRows
class TranslationsUnifiedCatalogHomeRowsEn {
	TranslationsUnifiedCatalogHomeRowsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Customise Home'
	String get customize => 'Customise Home';

	/// en: 'Move or hide rows, or build one from a filter'
	String get customizeSubtitle => 'Move or hide rows, or build one from a filter';

	/// en: 'Move, hide or edit your rows. Featured and Continue Watching stay where they are.'
	String get customizeIntro => 'Move, hide or edit your rows. Featured and Continue Watching stay where they are.';

	/// en: 'Featured'
	String get featured => 'Featured';

	/// en: 'Always at the top'
	String get alwaysFirst => 'Always at the top';

	/// en: 'Always second'
	String get alwaysSecond => 'Always second';

	/// en: 'fixed'
	String get fixed => 'fixed';

	/// en: 'Done'
	String get done => 'Done';

	/// en: 'Move up'
	String get moveUp => 'Move up';

	/// en: 'Move down'
	String get moveDown => 'Move down';

	/// en: 'Hide'
	String get hide => 'Hide';

	/// en: 'Show'
	String get show => 'Show';

	/// en: 'Edit'
	String get edit => 'Edit';

	/// en: 'Remove'
	String get remove => 'Remove';

	/// en: 'hidden'
	String get hiddenNote => 'hidden';

	/// en: 'empty'
	String get emptyNote => 'empty';

	/// en: 'short row'
	String get shortRow => 'short row';

	/// en: 'Own row'
	String get ownRow => 'Own row';

	/// en: 'Pleya row'
	String get pleyaRow => 'Pleya row';

	/// en: 'New row'
	String get newRow => 'New row';

	/// en: 'From a filter on films or series'
	String get newRowSubtitle => 'From a filter on films or series';

	/// en: 'All ${count}, in ${catalog}'
	String allInCatalog({required Object count, required Object catalog}) => 'All ${count}, in ${catalog}';

	/// en: 'New row'
	String get wizardTitle => 'New row';

	/// en: 'Edit row'
	String get wizardEditTitle => 'Edit row';

	/// en: 'Name and type'
	String get stepName => 'Name and type';

	/// en: 'Filters'
	String get stepFilters => 'Filters';

	/// en: 'Preview'
	String get stepPreview => 'Preview';

	/// en: 'A row shows the films or series that match a filter.'
	String get stepNameBody => 'A row shows the films or series that match a filter.';

	/// en: 'The same choices as in the full catalogue. Every line opens its own list.'
	String get stepFiltersBody => 'The same choices as in the full catalogue. Every line opens its own list.';

	/// en: 'This is how the row will look on Home.'
	String get stepPreviewBody => 'This is how the row will look on Home.';

	/// en: 'Type'
	String get kind => 'Type';

	/// en: 'Name'
	String get name => 'Name';

	/// en: 'Leave empty and the name follows the filter, and keeps following it.'
	String get nameHint => 'Leave empty and the name follows the filter, and keeps following it.';

	/// en: 'Status'
	String get status => 'Status';

	/// en: 'Genre'
	String get genre => 'Genre';

	/// en: 'Year'
	String get year => 'Year';

	/// en: 'Sources'
	String get sources => 'Sources';

	/// en: 'Sorting'
	String get sorting => 'Sorting';

	/// en: 'All years'
	String get allYears => 'All years';

	/// en: 'Next'
	String get next => 'Next';

	/// en: 'Back'
	String get back => 'Back';

	/// en: 'Add row'
	String get addRow => 'Add row';

	/// en: 'Save row'
	String get saveRow => 'Save row';

	/// en: 'Adjust filters'
	String get adjustFilters => 'Adjust filters';

	/// en: 'Lands directly under Continue Watching. You can move it afterwards in Customise Home.'
	String get landsBelowContinue => 'Lands directly under Continue Watching. You can move it afterwards in Customise Home.';

	/// en: 'Nothing matches this filter'
	String get emptyPreviewTitle => 'Nothing matches this filter';

	/// en: 'Widen the filter, or pick a different sort.'
	String get emptyPreviewBody => 'Widen the filter, or pick a different sort.';

	/// en: '+${count}'
	String morePosters({required Object count}) => '+${count}';

	/// en: 'Drag the handle to move a row. Featured and Continue Watching stay where they are.'
	String get dragIntro => 'Drag the handle to move a row. Featured and Continue Watching stay where they are.';

	/// en: 'Drag the handle to move a row. Tap one of your own rows to edit it.'
	String get dragIntroTablet => 'Drag the handle to move a row. Tap one of your own rows to edit it.';

	/// en: 'Drag a row with the mouse to its new place. Featured and Continue Watching stay where they are.'
	String get dragIntroDesktop => 'Drag a row with the mouse to its new place. Featured and Continue Watching stay where they are.';

	/// en: 'Fixed'
	String get sectionFixed => 'Fixed';

	/// en: 'Your rows'
	String get sectionYours => 'Your rows';

	/// en: '${shown} of ${total} on Home'
	String onHomeCount({required Object shown, required Object total}) => '${shown} of ${total} on Home';

	/// en: '${count} titles'
	String titlesCount({required Object count}) => '${count} titles';

	/// en: '${count} sources'
	String sourcesCount({required Object count}) => '${count} sources';

	/// en: 'off by default'
	String get optInNote => 'off by default';

	/// en: 'Plex only'
	String get onlyPlex => 'Plex only';

	/// en: 'Hide on Home'
	String get hideOnHome => 'Hide on Home';

	/// en: 'Show on Home'
	String get showOnHome => 'Show on Home';

	/// en: 'All in ${catalog}'
	String allInCatalogMenu({required Object catalog}) => 'All in ${catalog}';

	/// en: 'More actions'
	String get moreActions => 'More actions';

	/// en: 'Move'
	String get dragHandle => 'Move';

	/// en: 'Row ${position} of ${total}'
	String rowPosition({required Object position, required Object total}) => 'Row ${position} of ${total}';

	/// en: 'Delete this row?'
	String get removeTitle => 'Delete this row?';

	/// en: '${name} disappears from Home. The titles themselves stay. This cannot be undone.'
	String removeBody({required Object name}) => '${name} disappears from Home. The titles themselves stay. This cannot be undone.';

	/// en: 'Step ${step} of 3'
	String stepOf({required Object step}) => 'Step ${step} of 3';

	/// en: 'Close'
	String get close => 'Close';

	/// en: 'Edit ${name}'
	String editRowTitle({required Object name}) => 'Edit ${name}';

	/// en: 'Tap one of your own rows to edit it, or make a new one.'
	String get pickRowToEdit => 'Tap one of your own rows to edit it, or make a new one.';
}

// Path: tvMyPleya.semantics
class TranslationsTvMyPleyaSemanticsEn {
	TranslationsTvMyPleyaSemanticsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '${title}. ${subtitle}'
	String tile({required Object title, required Object subtitle}) => '${title}. ${subtitle}';

	/// en: '${title}. ${subtitle}. ${count}'
	String tileWithCount({required Object title, required Object subtitle, required Object count}) => '${title}. ${subtitle}. ${count}';
}

// Path: assistant.household
class TranslationsAssistantHouseholdEn {
	TranslationsAssistantHouseholdEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Children at home'
	String get title => 'Children at home';

	/// en: 'No children entered yet'
	String get tileNone => 'No children entered yet';

	/// en: '${n} children'
	String tileCount({required Object n}) => '${n} children';

	/// en: '1 child'
	String get tileOne => '1 child';

	/// en: 'Children'
	String get section => 'Children';

	/// en: '${n} children'
	String count({required Object n}) => '${n} children';

	/// en: '1 child'
	String get countOne => '1 child';

	/// en: 'Add child'
	String get add => 'Add child';

	/// en: 'Edit child'
	String get edit => 'Edit child';

	/// en: 'On this device only. Big P uses this to filter suggestions for your children, on every profile. Names never go to the AI model, only the age of the youngest child.'
	String get note => 'On this device only. Big P uses this to filter suggestions for your children, on every profile. Names never go to the AI model, only the age of the youngest child.';

	/// en: 'No children yet'
	String get emptyTitle => 'No children yet';

	/// en: 'Name'
	String get name => 'Name';

	/// en: 'Birth month'
	String get birth => 'Birth month';

	/// en: 'Month'
	String get month => 'Month';

	/// en: 'Year'
	String get year => 'Year';

	/// en: '${n} years'
	String ageYears({required Object n}) => '${n} years';

	/// en: '${n} months'
	String ageMonths({required Object n}) => '${n} months';

	/// en: 'Newborn'
	String get ageNewborn => 'Newborn';

	/// en: 'No longer counted'
	String get ageIgnored => 'No longer counted';

	/// en: 'Now ${age}'
	String preview({required Object age}) => 'Now ${age}';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Delete'
	String get delete => 'Delete';

	/// en: 'Delete ${name}?'
	String deleteTitle({required Object name}) => 'Delete ${name}?';

	/// en: 'Big P will no longer filter for this child.'
	String get deleteBody => 'Big P will no longer filter for this child.';

	/// en: 'Big P will ask for the children again when you ask about your children.'
	String get deleteLast => 'Big P will ask for the children again when you ask about your children.';

	/// en: 'At most 8 children.'
	String get limit => 'At most 8 children.';

	/// en: 'Up and down chooses. Right goes to the year, OK to Save.'
	String get tvHint => 'Up and down chooses. Right goes to the year, OK to Save.';

	/// en: 'Which children?'
	String get cardTitle => 'Which children?';

	/// en: 'Add them once. Big P then filters with this on every profile. Names and months stay on this device. The AI model only gets the age of the youngest child.'
	String get cardBody => 'Add them once. Big P then filters with this on every profile. Names and months stay on this device. The AI model only gets the age of the youngest child.';

	/// en: 'There are already 8 children at home. Change them under Settings > Big P > Children at home.'
	String get cardFull => 'There are already 8 children at home. Change them under Settings > Big P > Children at home.';

	/// en: 'Add another child'
	String get addAnother => 'Add another child';

	/// en: 'Save and keep searching'
	String get saveAndSearch => 'Save and keep searching';

	List<String> get months => [
		'January',
		'February',
		'March',
		'April',
		'May',
		'June',
		'July',
		'August',
		'September',
		'October',
		'November',
		'December',
	];
}

// Path: assistant.kids
class TranslationsAssistantKidsEn {
	TranslationsAssistantKidsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'First I need to know how old the children are.'
	String get agesFirst => 'First I need to know how old the children are.';

	/// en: 'I do not know yet which children you mean or how old they are, so I show no titles.'
	String get householdFirst => 'I do not know yet which children you mean or how old they are, so I show no titles.';

	/// en: 'I have no title that suits the children's ages. Ask me another way.'
	String get noFit => 'I have no title that suits the children\'s ages. Ask me another way.';

	/// en: 'Pleya asks'
	String get header => 'Pleya asks';

	/// en: 'How old are the children?'
	String get title => 'How old are the children?';

	/// en: 'So I can keep the titles suitable. This stays on this device and with this profile only.'
	String get body => 'So I can keep the titles suitable. This stays on this device and with this profile only.';

	/// en: '${age} years'
	String age({required Object age}) => '${age} years';

	/// en: 'Save and keep looking'
	String get save => 'Save and keep looking';
}

// Path: assistant.memory
class TranslationsAssistantMemoryEn {
	TranslationsAssistantMemoryEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Remembered: ${value}.'
	String stored({required Object value}) => 'Remembered: ${value}.';

	/// en: 'Replaced with: ${value}.'
	String replaced({required Object value}) => 'Replaced with: ${value}.';

	/// en: 'Forgotten: ${value}.'
	String forgotten({required Object value}) => 'Forgotten: ${value}.';

	/// en: 'That did not work. Nothing was changed.'
	String get failed => 'That did not work. Nothing was changed.';

	/// en: 'This proposal belonged to another profile. Nothing was changed.'
	String get profileChanged => 'This proposal belonged to another profile. Nothing was changed.';

	/// en: 'The memory is off. Nothing was changed.'
	String get off => 'The memory is off. Nothing was changed.';

	/// en: 'This memory was edited in the meantime. Nothing was changed.'
	String get changed => 'This memory was edited in the meantime. Nothing was changed.';

	/// en: 'This is now a children's profile. Big P uses no memory there; nothing was changed.'
	String get kids => 'This is now a children\'s profile. Big P uses no memory there; nothing was changed.';

	/// en: 'Remembering and a story question do not go in one message. Do you want me to remember this?'
	String get storyAsk => 'Remembering and a story question do not go in one message. Do you want me to remember this?';

	/// en: 'Remembering and a story question do not go in one message. Ask them one at a time.'
	String get storyOnly => 'Remembering and a story question do not go in one message. Ask them one at a time.';

	/// en: 'I do not keep children's ages here. Set them under Children's profile.'
	String get refusedAges => 'I do not keep children\'s ages here. Set them under Children\'s profile.';

	/// en: 'I do not keep a language preference here. Set it in the language settings, under Language & subtitles.'
	String get refusedLanguage => 'I do not keep a language preference here. Set it in the language settings, under Language & subtitles.';

	/// en: 'That is too long to remember. A memory is one sentence of at most ${max} characters.'
	String refusedTooLong({required Object max}) => 'That is too long to remember. A memory is one sentence of at most ${max} characters.';

	/// en: 'The memory is full. Remove a memory first, then I can remember this.'
	String get refusedFull => 'The memory is full. Remove a memory first, then I can remember this.';

	/// en: 'I did not remember that. Nothing was stored.'
	String get notStored => 'I did not remember that. Nothing was stored.';

	/// en: 'That was already in your memory.'
	String get alreadyStored => 'That was already in your memory.';

	/// en: 'View memory'
	String get view => 'View memory';

	late final TranslationsAssistantMemoryCardEn card = TranslationsAssistantMemoryCardEn.internal(_root);
	late final TranslationsAssistantMemoryCategoriesEn categories = TranslationsAssistantMemoryCategoriesEn.internal(_root);
	late final TranslationsAssistantMemoryScreenEn screen = TranslationsAssistantMemoryScreenEn.internal(_root);
	late final TranslationsAssistantMemorySyncEn sync = TranslationsAssistantMemorySyncEn.internal(_root);
}

// Path: assistant.mobile
class TranslationsAssistantMobileEn {
	TranslationsAssistantMobileEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Hi ${name}, what are we looking for?'
	String greeting({required Object name}) => 'Hi ${name}, what are we looking for?';

	/// en: 'I don't have a brain yet.'
	String get noModelTitle => 'I don\'t have a brain yet.';

	/// en: 'Pick a language model and I'll find movies, request titles and run your servers.'
	String get noModelBody => 'Pick a language model and I\'ll find movies, request titles and run your servers.';

	/// en: 'Set up model'
	String get setup => 'Set up model';

	/// en: 'Your setting follows you to your iPad and Apple TV through iCloud Keychain.'
	String get icloudNote => 'Your setting follows you to your iPad and Apple TV through iCloud Keychain.';

	/// en: 'Listening…'
	String get listening => 'Listening…';

	/// en: 'Say your question, or type it.'
	String get listeningHint => 'Say your question, or type it.';

	/// en: 'Ask more'
	String get askFurther => 'Ask more';

	/// en: '${n} more titles'
	String moreTitles({required Object n}) => '${n} more titles';

	/// en: 'Ask Big P'
	String get searchAsk => 'Ask Big P';

	/// en: 'Summon Big P'
	String get faceButton => 'Summon Big P';

	/// en: 'Choose first: confirm or cancel.'
	String get notConfirmedYet => 'Choose first: confirm or cancel.';

	/// en: 'New conversation'
	String get newConversation => 'New conversation';

	/// en: 'New'
	String get newConversationShort => 'New';
}

// Path: assistant.locked
class TranslationsAssistantLockedEn {
	TranslationsAssistantLockedEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Not available on this account'
	String get badge => 'Not available on this account';

	/// en: 'Big P is not turned on for this account yet'
	String get title => 'Big P is not turned on for this account yet';

	/// en: 'With Big P you ask Pleya to do admin tasks, such as scanning a library or creating a user. It is a Pleya feature that this account does not have yet.'
	String get body => 'With Big P you ask Pleya to do admin tasks, such as scanning a library or creating a user. It is a Pleya feature that this account does not have yet.';

	/// en: 'You cannot turn it on or buy it here. Once your account has access, this tile opens the question screen.'
	String get note => 'You cannot turn it on or buy it here. Once your account has access, this tile opens the question screen.';

	/// en: 'Back to My Pleya'
	String get back => 'Back to My Pleya';
}

// Path: assistant.setup
class TranslationsAssistantSetupEn {
	TranslationsAssistantSetupEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Not set up yet'
	String get badge => 'Not set up yet';

	/// en: 'To use Big P, first set up an AI provider.'
	String get title => 'To use Big P, first set up an AI provider.';

	/// en: 'Big P sends your question to a language model to understand what you mean. Pleya checks your rights, asks for confirmation on sensitive actions and carries them out itself.'
	String get body => 'Big P sends your question to a language model to understand what you mean. Pleya checks your rights, asks for confirmation on sensitive actions and carries them out itself.';

	/// en: 'Set up Big P'
	String get action => 'Set up Big P';

	/// en: 'Back'
	String get back => 'Back';
}

// Path: assistant.idle
class TranslationsAssistantIdleEn {
	TranslationsAssistantIdleEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Hi ${name}, what needs doing?'
	String greeting({required Object name}) => 'Hi ${name}, what needs doing?';

	/// en: 'Ready for your question · ${servers}'
	String status({required Object servers}) => 'Ready for your question · ${servers}';

	/// en: 'Ask Big P'
	String get ask => 'Ask Big P';

	/// en: 'For example'
	String get examplesHeader => 'For example';
}

// Path: assistant.examples
class TranslationsAssistantExamplesEn {
	TranslationsAssistantExamplesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	List<String> get tonight => [
		'What in my library can I watch tonight?',
		'Pick a comedy from my library for tonight.',
		'Find an exciting movie in my library for tonight.',
	];
	List<String> get startSeries => [
		'Which series in my library can I start tonight?',
	];
	List<String> get forKids => [
		'Do I have something for the kids?',
	];
	List<String> get unwatched => [
		'Which films in my library have I not seen yet?',
		'Which movies have sat unwatched in my library for a long time?',
	];
	List<String> get recentlyAdded => [
		'What was added this week?',
		'Which series were added recently?',
	];
	List<String> get describe => [
		'Find me a film about space.',
		'I want a slow detective series for a rainy Sunday.',
	];
	List<String> get trending => [
		'What is popular right now?',
		'Which popular new movies don\'t I have yet?',
	];
	List<String> get request => [
		'Which thrillers from this year could I add to my library?',
		'Find a science fiction series worth requesting.',
	];
	List<String> get trakt => [
		'Which titles on my Trakt watchlist can I watch here tonight?',
	];
	List<String> get history => [
		'What did I watch lately?',
		'Give me a tip based on what I watched.',
	];
	List<String> get memory => [
		'What do you remember about me?',
	];
	List<String> get watchStats => [
		'Who watched the most this week?',
		'Who is watching right now?',
	];
	List<String> get together => [
		'What can I watch with my family tonight?',
	];
	List<String> get servers => [
		'Which of my servers are online?',
	];
	List<String> get jobs => [
		'Which tasks are running on my servers now?',
	];
	List<String> get retryJobs => [
		'Which tasks failed on my servers today? Restart them.',
	];
	List<String> get users => [
		'Who has access to my servers?',
	];
	List<String> get compare => [
		'Which films are missing between my servers?',
	];
	List<String> get doctor => [
		'Check my library for missing episodes.',
		'Check my library for duplicate films.',
	];
	List<String> get homeRow => [
		'Make a Home row of action films from the nineties.',
	];
	List<String> get scan => [
		'Scan all movie libraries on all my servers.',
	];
	List<String> get playback => [
		'Why is this stream stuttering?',
	];
}

// Path: assistant.listening
class TranslationsAssistantListeningEn {
	TranslationsAssistantListeningEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'I'm listening…'
	String get title => 'I\'m listening…';

	/// en: 'Speak your question.'
	String get body => 'Speak your question.';

	/// en: 'Text entry failed. Try again.'
	String get failed => 'Text entry failed. Try again.';
}

// Path: assistant.working
class TranslationsAssistantWorkingEn {
	TranslationsAssistantWorkingEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Let me check…'
	String get status => 'Let me check…';

	/// en: 'Working on your question…'
	String get busy => 'Working on your question…';

	/// en: 'Found so far. Big P is still checking…'
	String get stillChecking => 'Found so far. Big P is still checking…';
}

// Path: assistant.steps
class TranslationsAssistantStepsEn {
	TranslationsAssistantStepsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '${server} · ${step}'
	String withServer({required Object server, required Object step}) => '${server} · ${step}';

	/// en: 'Checking servers'
	String get listServers => 'Checking servers';

	/// en: 'Fetching libraries'
	String get listLibraries => 'Fetching libraries';

	/// en: 'Finding the title'
	String get findMedia => 'Finding the title';

	/// en: 'Fetching jobs'
	String get listJobs => 'Fetching jobs';

	/// en: 'Fetching users'
	String get listUsers => 'Fetching users';

	/// en: 'Scanning library'
	String get scanLibrary => 'Scanning library';

	/// en: 'Refreshing metadata'
	String get refreshMetadata => 'Refreshing metadata';

	/// en: 'Cancelling job'
	String get cancelJob => 'Cancelling job';

	/// en: 'Retrying job'
	String get retryJob => 'Retrying job';

	/// en: 'Creating user'
	String get createUser => 'Creating user';

	/// en: 'Setting library access'
	String get setUserLibraryAccess => 'Setting library access';

	/// en: 'Removing user'
	String get removeUser => 'Removing user';

	/// en: 'Searching the catalog'
	String get searchCatalog => 'Searching the catalog';

	/// en: 'Creating home row'
	String get createHomeRow => 'Creating home row';

	/// en: 'Creating collection'
	String get createCollection => 'Creating collection';

	/// en: 'Comparing servers'
	String get compareServers => 'Comparing servers';

	/// en: 'Fetching watch statistics'
	String get watchStats => 'Fetching watch statistics';

	/// en: 'Checking what you watched'
	String get myWatching => 'Checking what you watched';

	/// en: 'Checking your Trakt watchlist'
	String get traktWatchlist => 'Checking your Trakt watchlist';

	/// en: 'Matching what you both like'
	String get recommendTogether => 'Matching what you both like';

	/// en: 'Checking request status'
	String get requestStatus => 'Checking request status';

	/// en: 'Diagnosing playback'
	String get diagnosePlayback => 'Diagnosing playback';

	/// en: 'Changing playback'
	String get changePlayback => 'Changing playback';

	/// en: 'Diagnosing the library'
	String get diagnoseLibrary => 'Diagnosing the library';

	/// en: 'Checking what is trending'
	String get trendingTitles => 'Checking what is trending';

	/// en: 'Finding similar titles'
	String get similarTitles => 'Finding similar titles';

	/// en: 'Downloading next episodes'
	String get downloadNext => 'Downloading next episodes';

	/// en: 'Finding subtitles'
	String get findSubtitles => 'Finding subtitles';

	/// en: 'Downloading subtitle'
	String get downloadSubtitle => 'Downloading subtitle';

	/// en: 'Searching Seerr'
	String get findRequestTitle => 'Searching Seerr';

	/// en: 'Finding matching titles'
	String get discoverRequestTitles => 'Finding matching titles';

	/// en: 'Requesting title'
	String get requestTitle => 'Requesting title';

	/// en: 'Finding the title'
	String get findTitle => 'Finding the title';

	/// en: 'Checking your memory'
	String get recallMemory => 'Checking your memory';

	/// en: 'Preparing a memory'
	String get rememberFact => 'Preparing a memory';

	/// en: 'Preparing to forget'
	String get forgetFact => 'Preparing to forget';

	/// en: 'Working'
	String get fallback => 'Working';
}

// Path: assistant.jobs
class TranslationsAssistantJobsEn {
	TranslationsAssistantJobsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations
	late final TranslationsAssistantJobsScanLibraryEn scanLibrary = TranslationsAssistantJobsScanLibraryEn.internal(_root);
	late final TranslationsAssistantJobsRetryJobEn retryJob = TranslationsAssistantJobsRetryJobEn.internal(_root);
	late final TranslationsAssistantJobsKindsEn kinds = TranslationsAssistantJobsKindsEn.internal(_root);
}

// Path: assistant.result
class TranslationsAssistantResultEn {
	TranslationsAssistantResultEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Carried out by Pleya'
	String get doneBy => 'Carried out by Pleya';

	/// en: 'Not carried out by Pleya'
	String get notDoneBy => 'Not carried out by Pleya';

	/// en: 'Done'
	String get done => 'Done';

	/// en: 'Cancel'
	String get cancel => 'Cancel';
}

// Path: assistant.actions
class TranslationsAssistantActionsEn {
	TranslationsAssistantActionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Scan started'
	String get scanLibrary => 'Scan started';

	/// en: 'Metadata refresh started'
	String get refreshMetadata => 'Metadata refresh started';

	/// en: 'Job cancelled'
	String get cancelJob => 'Job cancelled';

	/// en: 'Job restarted'
	String get retryJob => 'Job restarted';

	/// en: 'User created'
	String get createUser => 'User created';

	/// en: 'Access changed'
	String get setLibraryAccess => 'Access changed';

	/// en: 'User removed'
	String get removeUser => 'User removed';

	/// en: 'Home row created'
	String get createHomeRow => 'Home row created';

	/// en: 'Collection created'
	String get createCollection => 'Collection created';

	/// en: 'Request sent'
	String get requestTitle => 'Request sent';

	/// en: 'Download started'
	String get downloadEpisodes => 'Download started';

	/// en: 'Subtitle downloaded'
	String get downloadSubtitle => 'Subtitle downloaded';

	/// en: 'Playback changed'
	String get changePlayback => 'Playback changed';
}

// Path: assistant.confirm
class TranslationsAssistantConfirmEn {
	TranslationsAssistantConfirmEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Pleya asks for confirmation'
	String get header => 'Pleya asks for confirmation';

	late final TranslationsAssistantConfirmTitlesEn titles = TranslationsAssistantConfirmTitlesEn.internal(_root);

	/// en: 'User'
	String get user => 'User';

	/// en: 'Server'
	String get server => 'Server';

	/// en: 'Access'
	String get access => 'Access';

	/// en: 'All libraries'
	String get allLibraries => 'All libraries';

	/// en: 'Titles'
	String get titlesLabel => 'Titles';

	/// en: 'Admin'
	String get admin => 'Admin';

	/// en: 'Yes'
	String get yes => 'Yes';

	/// en: 'No'
	String get no => 'No';

	/// en: 'Password'
	String get password => 'Password';

	/// en: 'Choose a password'
	String get passwordPlaceholder => 'Choose a password';

	/// en: 'This password does not go to Big P or to the AI provider.'
	String get passwordNote => 'This password does not go to Big P or to the AI provider.';

	/// en: 'Confirm'
	String get approve => 'Confirm';

	/// en: 'Create'
	String get create => 'Create';
}

// Path: assistant.notes
class TranslationsAssistantNotesEn {
	TranslationsAssistantNotesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Managed Plex Home user, with a share on this server.'
	String get plexManagedHomeUser => 'Managed Plex Home user, with a share on this server.';

	/// en: 'A share on this Plex server.'
	String get plexShare => 'A share on this Plex server.';

	/// en: 'Member of your Plex Home. Only the share on this server changes.'
	String get plexHomeMember => 'Member of your Plex Home. Only the share on this server changes.';

	/// en: 'Replaces all existing access of this user on this server.'
	String get replacesAllAccess => 'Replaces all existing access of this user on this server.';
}

// Path: assistant.ends
class TranslationsAssistantEndsEn {
	TranslationsAssistantEndsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'There is nothing Big P can do on your servers right now.'
	String get noTools => 'There is nothing Big P can do on your servers right now.';

	/// en: 'This model cannot use tools. Pick another model in the Big P settings.'
	String get toolsUnsupported => 'This model cannot use tools. Pick another model in the Big P settings.';

	/// en: 'That took too many steps. Try a shorter question.'
	String get stepLimit => 'That took too many steps. Try a shorter question.';

	/// en: 'Big P is not available on this account.'
	String get notEntitled => 'Big P is not available on this account.';

	/// en: 'The AI provider rejected the key. Check it in the Big P settings.'
	String get providerUnauthorized => 'The AI provider rejected the key. Check it in the Big P settings.';

	/// en: 'The AI provider cannot be reached.'
	String get providerUnreachable => 'The AI provider cannot be reached.';

	/// en: 'The AI provider did not answer in time.'
	String get providerTimeout => 'The AI provider did not answer in time.';

	/// en: 'The AI provider gave an unexpected answer.'
	String get providerBadResponse => 'The AI provider gave an unexpected answer.';

	/// en: 'Nothing was changed.'
	String get nothingChanged => 'Nothing was changed.';

	/// en: 'The chosen model is gone. Pick another one in the Big P settings.'
	String get modelMissing => 'The chosen model is gone. Pick another one in the Big P settings.';

	/// en: 'Your profile or server connection changed. Run the check again.'
	String get sourceChanged => 'Your profile or server connection changed. Run the check again.';

	/// en: 'The libraries are still loading. Try again in a moment.'
	String get librariesLoading => 'The libraries are still loading. Try again in a moment.';

	/// en: 'I do not know that library.'
	String get unknownLibrary => 'I do not know that library.';

	/// en: 'This command could not be carried out with the available server functions.'
	String get operationUnavailable => 'This command could not be carried out with the available server functions.';

	/// en: 'You do not have permission for this administration command on the server.'
	String get permissionDenied => 'You do not have permission for this administration command on the server.';

	/// en: 'Something went wrong while looking that up. Please try again.'
	String get malformedToolCall => 'Something went wrong while looking that up. Please try again.';

	/// en: 'The check reached its limit before it covered everything. Ask about a smaller part of the library.'
	String get checkLimit => 'The check reached its limit before it covered everything. Ask about a smaller part of the library.';
}

// Path: assistant.settings
class TranslationsAssistantSettingsEn {
	TranslationsAssistantSettingsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Set up Big P'
	String get title => 'Set up Big P';

	/// en: 'Choose where Big P gets its language model'
	String get providerHeading => 'Choose where Big P gets its language model';

	/// en: 'Ollama server'
	String get ollamaServer => 'Ollama server';

	/// en: 'Runs on your own network, for example on your NAS.'
	String get ollamaServerDescription => 'Runs on your own network, for example on your NAS.';

	/// en: 'Ollama Cloud'
	String get ollamaCloud => 'Ollama Cloud';

	/// en: 'Models that Ollama runs for you.'
	String get ollamaCloudDescription => 'Models that Ollama runs for you.';

	/// en: 'OpenRouter'
	String get openRouter => 'OpenRouter';

	/// en: 'One key for models from several vendors.'
	String get openRouterDescription => 'One key for models from several vendors.';

	/// en: 'Server address'
	String get needsAddress => 'Server address';

	/// en: 'API key'
	String get needsKey => 'API key';

	/// en: 'Your question goes to the provider, with the names of libraries, servers and users needed to answer it. Passwords and tokens stay in Pleya.'
	String get dataNote => 'Your question goes to the provider, with the names of libraries, servers and users needed to answer it. Passwords and tokens stay in Pleya.';

	/// en: 'Server address'
	String get serverUrl => 'Server address';

	/// en: 'http://192.168.1.10:11434'
	String get serverUrlHint => 'http://192.168.1.10:11434';

	/// en: 'Extra header name (optional)'
	String get headerName => 'Extra header name (optional)';

	/// en: 'Extra header value'
	String get headerValue => 'Extra header value';

	/// en: 'Only needed when the server sits behind a reverse proxy that asks for its own header.'
	String get headerHelp => 'Only needed when the server sits behind a reverse proxy that asks for its own header.';

	/// en: 'API key'
	String get apiKey => 'API key';

	/// en: 'Fetch models'
	String get fetchModels => 'Fetch models';

	/// en: 'Choose a model'
	String get modelsHeading => 'Choose a model';

	/// en: 'Only models that can use tools are listed.'
	String get modelsHelp => 'Only models that can use tools are listed.';

	/// en: 'No models here can use tools. Install or pick one that can.'
	String get noToolModels => 'No models here can use tools. Install or pick one that can.';

	/// en: 'Test connection'
	String get test => 'Test connection';

	/// en: 'Connection works with ${model}'
	String testOk({required Object model}) => 'Connection works with ${model}';

	/// en: 'The chosen model is no longer available.'
	String get modelMissing => 'The chosen model is no longer available.';

	/// en: 'Save'
	String get save => 'Save';

	/// en: 'Change'
	String get change => 'Change';

	/// en: 'Turn off Big P'
	String get disable => 'Turn off Big P';

	/// en: 'Turn off Big P?'
	String get disableConfirm => 'Turn off Big P?';

	/// en: 'The provider and key are removed from this device. You can set Big P up again at any time.'
	String get disableBody => 'The provider and key are removed from this device. You can set Big P up again at any time.';

	/// en: 'Replace the Big P setup?'
	String get unreadableTitle => 'Replace the Big P setup?';

	/// en: 'Your iCloud keychain holds a Big P setup from a newer Pleya version on another device. This version cannot read it. Replacing it changes the setup on all your devices.'
	String get unreadableBody => 'Your iCloud keychain holds a Big P setup from a newer Pleya version on another device. This version cannot read it. Replacing it changes the setup on all your devices.';

	/// en: 'Replace'
	String get replace => 'Replace';

	/// en: 'Model'
	String get currentModel => 'Model';

	/// en: 'Stored, hidden'
	String get keyStored => 'Stored, hidden';

	/// en: 'Enter an address that starts with http:// or https://.'
	String get errorUrlInvalid => 'Enter an address that starts with http:// or https://.';

	/// en: 'This header name or value is not valid.'
	String get errorHeaderInvalid => 'This header name or value is not valid.';

	/// en: 'Enter the API key.'
	String get errorKeyRequired => 'Enter the API key.';

	/// en: 'The key was rejected.'
	String get errorUnauthorized => 'The key was rejected.';

	/// en: 'Server not reachable. Check the address and, for https, the certificate.'
	String get errorUnreachable => 'Server not reachable. Check the address and, for https, the certificate.';

	/// en: 'The server did not answer in time.'
	String get errorTimeout => 'The server did not answer in time.';

	/// en: 'This model cannot use tools.'
	String get errorToolsUnsupported => 'This model cannot use tools.';

	/// en: 'Unexpected answer from the server. Check the address.'
	String get errorBadResponse => 'Unexpected answer from the server. Check the address.';

	/// en: 'Refresh'
	String get refreshModels => 'Refresh';

	/// en: 'Show more (${count})'
	String showMore({required Object count}) => 'Show more (${count})';

	/// en: 'Updated today'
	String get updatedToday => 'Updated today';

	/// en: '(one) {Updated yesterday} (other) {Updated ${n} days ago}'
	String updatedDays({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Updated yesterday',
		other: 'Updated ${n} days ago',
	);

	/// en: '(one) {Updated a month ago} (other) {Updated ${n} months ago}'
	String updatedMonths({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Updated a month ago',
		other: 'Updated ${n} months ago',
	);

	/// en: '(one) {Updated a year ago} (other) {Updated ${n} years ago}'
	String updatedYears({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: 'Updated a year ago',
		other: 'Updated ${n} years ago',
	);

	/// en: '${size} context'
	String contextLength({required Object size}) => '${size} context';

	/// en: 'Free'
	String get priceFree => 'Free';

	/// en: 'Low cost'
	String get priceLow => 'Low cost';

	/// en: 'Mid-priced'
	String get priceMedium => 'Mid-priced';

	/// en: 'Expensive'
	String get priceHigh => 'Expensive';

	/// en: '${model} is no longer offered. Pick another model below.'
	String savedModelGone({required Object model}) => '${model} is no longer offered. Pick another model below.';

	/// en: 'Update model'
	String get updateModel => 'Update model';

	/// en: 'Updating: ${status}'
	String updating({required Object status}) => 'Updating: ${status}';

	/// en: '${model} is up to date'
	String updateDone({required Object model}) => '${model} is up to date';

	/// en: 'Ollama no longer has this model in its library. Pick another model.'
	String get pullErrorUnknown => 'Ollama no longer has this model in its library. Pick another model.';

	/// en: 'Not enough disk space on the server to update the model.'
	String get pullErrorDisk => 'Not enough disk space on the server to update the model.';

	/// en: 'Updating the model failed: ${reason}'
	String pullErrorFailed({required Object reason}) => 'Updating the model failed: ${reason}';

	/// en: 'Search the web'
	String get webSearch => 'Search the web';

	/// en: 'ollama.com key for web search (optional)'
	String get ollamaWebKey => 'ollama.com key for web search (optional)';

	/// en: 'Without this key Big P searches Wikipedia only.'
	String get ollamaWebKeyHelp => 'Without this key Big P searches Wikipedia only.';

	/// en: 'Off by default, so everything stays on your network. When on, the description of a title you look for goes to Wikipedia and, with an ollama.com key, to Ollama's web search.'
	String get webSearchNoteServer => 'Off by default, so everything stays on your network. When on, the description of a title you look for goes to Wikipedia and, with an ollama.com key, to Ollama\'s web search.';

	/// en: 'The description of a title you look for goes to Wikipedia and Ollama's web search.'
	String get webSearchNoteCloud => 'The description of a title you look for goes to Wikipedia and Ollama\'s web search.';

	/// en: 'The description of a title you look for goes to Wikipedia and OpenRouter's web search, which costs roughly 0.005 to 0.007 dollars per search.'
	String get webSearchNoteOpenRouter => 'The description of a title you look for goes to Wikipedia and OpenRouter\'s web search, which costs roughly 0.005 to 0.007 dollars per search.';

	/// en: 'Big P's voice'
	String get voice => 'Big P\'s voice';

	/// en: 'Short spoken reactions. Never while you dictate or watch something.'
	String get voiceNote => 'Short spoken reactions. Never while you dictate or watch something.';

	/// en: 'Add online information'
	String get factsOnline => 'Add online information';

	/// en: 'Big P then adds the age rating, genres, runtime, cast, score and streaming services of a title from TMDB, Trakt, TVmaze and Wikidata. Only the title or the title's ids go to those services, never your account or profile. With the switch off, Big P uses only your server and Seerr.'
	String get factsOnlineNote => 'Big P then adds the age rating, genres, runtime, cast, score and streaming services of a title from TMDB, Trakt, TVmaze and Wikidata. Only the title or the title\'s ids go to those services, never your account or profile. With the switch off, Big P uses only your server and Seerr.';

	/// en: 'Your own TMDB key'
	String get tmdbKey => 'Your own TMDB key';

	/// en: 'Free to request at themoviedb.org (Settings > API). Paste the 'API Read Access Token'. Seerr has its own TMDB, so Big P also works without a key, with fewer details.'
	String get tmdbKeyHelp => 'Free to request at themoviedb.org (Settings > API). Paste the \'API Read Access Token\'. Seerr has its own TMDB, so Big P also works without a key, with fewer details.';

	/// en: 'Key saved'
	String get tmdbKeyStored => 'Key saved';

	/// en: 'Save key'
	String get tmdbKeySave => 'Save key';

	/// en: 'Clear key'
	String get tmdbKeyClear => 'Clear key';

	/// en: 'Children's ages (this profile)'
	String get kidsAges => 'Children\'s ages (this profile)';

	/// en: 'Not set'
	String get kidsAgesNone => 'Not set';

	/// en: 'Clear ages'
	String get kidsAgesClear => 'Clear ages';

	/// en: '${ages} years'
	String kidsAgesValue({required Object ages}) => '${ages} years';

	/// en: 'Children's profile'
	String get kidsProfile => 'Children\'s profile';

	/// en: 'Big P only shows titles that suit the children's ages. Only for this profile, only on this device.'
	String get kidsProfileNote => 'Big P only shows titles that suit the children\'s ages. Only for this profile, only on this device.';

	/// en: 'Plex marks this account as restricted, so this is always on.'
	String get kidsProfileLocked => 'Plex marks this account as restricted, so this is always on.';

	/// en: 'No profile on this device has a PIN, so anyone can turn this off.'
	String get kidsProfileNoPin => 'No profile on this device has a PIN, so anyone can turn this off.';

	/// en: 'Turn off with the PIN of'
	String get kidsProfilePinTitle => 'Turn off with the PIN of';
}

// Path: assistant.tasks
class TranslationsAssistantTasksEn {
	TranslationsAssistantTasksEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Working on ${count} tasks · ${done} done'
	String working({required Object count, required Object done}) => 'Working on ${count} tasks · ${done} done';

	/// en: '${count} tasks are done.'
	String allDone({required Object count}) => '${count} tasks are done.';

	/// en: '${done} of ${count} tasks done.'
	String someDone({required Object done, required Object count}) => '${done} of ${count} tasks done.';

	/// en: 'Queued'
	String get queued => 'Queued';

	/// en: 'Working'
	String get running => 'Working';

	/// en: 'Waiting for confirmation'
	String get waiting => 'Waiting for confirmation';

	/// en: 'Done'
	String get completed => 'Done';

	/// en: 'Failed'
	String get failed => 'Failed';

	/// en: 'Cancelled'
	String get cancelled => 'Cancelled';

	/// en: '(one) {1 title found} (other) {${n} titles found}'
	String found({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n,
		one: '1 title found',
		other: '${n} titles found',
	);

	/// en: 'Choose what to request'
	String get choose => 'Choose what to request';

	/// en: 'Cancel all'
	String get cancelAll => 'Cancel all';

	/// en: 'Task ${n}'
	String numbered({required Object n}) => 'Task ${n}';

	/// en: 'Cancel: ${title}'
	String cancelTask({required Object title}) => 'Cancel: ${title}';
}

// Path: assistant.option
class TranslationsAssistantOptionEn {
	TranslationsAssistantOptionEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Requestable'
	String get notRequested => 'Requestable';
}

// Path: assistant.displays
class TranslationsAssistantDisplaysEn {
	TranslationsAssistantDisplaysEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '${count} titles on ${server} are missing on ${other}'
	String missing({required Object count, required Object server, required Object other}) => '${count} titles on ${server} are missing on ${other}';

	/// en: '${count}× watched'
	String plays({required Object count}) => '${count}× watched';

	/// en: 'No watch data available for ${server}.'
	String noSource({required Object server}) => 'No watch data available for ${server}.';

	/// en: '${count}×'
	String playsShort({required Object count}) => '${count}×';

	/// en: 'Right now'
	String get watchNow => 'Right now';

	/// en: 'Last ${n} days'
	String watchDays({required Object n}) => 'Last ${n} days';

	/// en: 'Nobody is watching right now.'
	String get nobodyNow => 'Nobody is watching right now.';

	/// en: 'No films are streaming right now.'
	String get noMoviesNow => 'No films are streaming right now.';

	/// en: 'No series are streaming right now.'
	String get noShowsNow => 'No series are streaming right now.';

	/// en: '${count} streams are playing whose type this server does not say.'
	String kindUnknownNow({required Object count}) => '${count} streams are playing whose type this server does not say.';

	/// en: '${count} other streams are playing right now.'
	String otherKindNow({required Object count}) => '${count} other streams are playing right now.';

	/// en: 'Films right now'
	String get watchNowMovies => 'Films right now';

	/// en: 'Series right now'
	String get watchNowShows => 'Series right now';

	/// en: 'Nothing was watched in this period.'
	String get nothingWatched => 'Nothing was watched in this period.';

	/// en: 'Not every server could be read in time, so this may be incomplete.'
	String get partialData => 'Not every server could be read in time, so this may be incomplete.';

	/// en: 'Watch stats'
	String get watchTitle => 'Watch stats';

	/// en: 'plays'
	String get playsTotal => 'plays';
}

// Path: assistant.clarify
class TranslationsAssistantClarifyEn {
	TranslationsAssistantClarifyEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Do you mean only what you watched, what the others watched, or everyone?'
	String get question => 'Do you mean only what you watched, what the others watched, or everyone?';

	/// en: 'Do you mean what the others watched, or everyone?'
	String get questionHousehold => 'Do you mean what the others watched, or everyone?';

	/// en: 'What did I watch${scope}?'
	String me({required Object scope}) => 'What did I watch${scope}?';

	/// en: 'Which ${kind} did I watch${scope}?'
	String meKind({required Object kind, required Object scope}) => 'Which ${kind} did I watch${scope}?';

	/// en: 'What did the others watch${scope}?'
	String others({required Object scope}) => 'What did the others watch${scope}?';

	/// en: 'Which ${kind} did the others watch${scope}?'
	String othersKind({required Object kind, required Object scope}) => 'Which ${kind} did the others watch${scope}?';

	/// en: 'What did everyone watch${scope}?'
	String everyone({required Object scope}) => 'What did everyone watch${scope}?';

	/// en: 'Which ${kind} did everyone watch${scope}?'
	String everyoneKind({required Object kind, required Object scope}) => 'Which ${kind} did everyone watch${scope}?';

	/// en: ' today'
	String get today => ' today';

	/// en: ' this week'
	String get week => ' this week';

	/// en: ' this month'
	String get month => ' this month';

	/// en: ' in the last ${n} days'
	String days({required Object n}) => ' in the last ${n} days';

	/// en: 'films'
	String get movies => 'films';

	/// en: 'series'
	String get shows => 'series';
}

// Path: assistant.followUp
class TranslationsAssistantFollowUpEn {
	TranslationsAssistantFollowUpEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Who is watching right now?'
	String get watchNow => 'Who is watching right now?';

	/// en: 'Who watched the most in the last 30 days?'
	String get watchMonth => 'Who watched the most in the last 30 days?';

	/// en: 'Who watched the most this week?'
	String get watchWeek => 'Who watched the most this week?';

	/// en: 'Who watched today?'
	String get watchToday => 'Who watched today?';

	/// en: 'Who watched yesterday?'
	String get watchYesterday => 'Who watched yesterday?';

	List<String> get tonight => [
		'Pick a comedy from my library for tonight.',
		'Find an exciting movie in my library for tonight.',
		'Do I have something for the kids?',
		'Which series in my library can I start tonight?',
	];
	List<String> get recent => [
		'What was added to my library lately?',
		'Which series were added recently?',
		'What was added this week?',
	];
	List<String> get unwatched => [
		'Which films in my library have I not seen yet?',
		'Which movies have sat unwatched in my library for a long time?',
	];
	List<String> get popular => [
		'Which popular films do I not have yet?',
		'Which popular new movies don\'t I have yet?',
	];

	/// en: 'Which films are missing between my servers?'
	String get missingMovies => 'Which films are missing between my servers?';

	/// en: 'Which series are missing between my servers?'
	String get missingShows => 'Which series are missing between my servers?';

	/// en: 'Which tasks are running on my servers now?'
	String get jobs => 'Which tasks are running on my servers now?';

	/// en: 'Did any task fail today?'
	String get failedJobs => 'Did any task fail today?';
}

// Path: assistant.match
class TranslationsAssistantMatchEn {
	TranslationsAssistantMatchEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'In your library · ${servers}'
	String inLibrary({required Object servers}) => 'In your library · ${servers}';

	/// en: 'possibly'
	String get maybe => 'possibly';

	/// en: 'Movie'
	String get movie => 'Movie';

	/// en: 'Series'
	String get show => 'Series';

	/// en: 'Episode'
	String get episode => 'Episode';

	/// en: 'S${season} E${episode}'
	String episodeCode({required Object season, required Object episode}) => 'S${season} E${episode}';

	/// en: 'On: ${services}'
	String watchOn({required Object services}) => 'On: ${services}';

	/// en: '+${count}'
	String more({required Object count}) => '+${count}';

	/// en: 'All'
	String get allAges => 'All';

	/// en: 'Score ${score}'
	String score({required Object score}) => 'Score ${score}';
}

// Path: unifiedCatalog.sort.fields
class TranslationsUnifiedCatalogSortFieldsEn {
	TranslationsUnifiedCatalogSortFieldsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Title'
	String get title => 'Title';

	/// en: 'Year'
	String get year => 'Year';

	/// en: 'Release date'
	String get releaseDate => 'Release date';

	/// en: 'Critics'
	String get criticRating => 'Critics';

	/// en: 'Audience'
	String get audienceRating => 'Audience';

	/// en: 'Rating'
	String get userRating => 'Rating';

	/// en: 'Age rating'
	String get contentRating => 'Age rating';

	/// en: 'Duration'
	String get duration => 'Duration';

	/// en: 'Progress'
	String get progress => 'Progress';

	/// en: 'Plays'
	String get plays => 'Plays';

	/// en: 'Added'
	String get addedAt => 'Added';

	/// en: 'Latest episode'
	String get lastContentAdded => 'Latest episode';

	/// en: 'Watched'
	String get recentlyWatched => 'Watched';

	/// en: 'Resolution'
	String get resolution => 'Resolution';
}

// Path: unifiedCatalog.filters.quick
class TranslationsUnifiedCatalogFiltersQuickEn {
	TranslationsUnifiedCatalogFiltersQuickEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'All'
	String get all => 'All';

	/// en: 'HDR'
	String get hdr => 'HDR';

	/// en: 'Dolby Vision'
	String get dolbyVision => 'Dolby Vision';

	/// en: 'HDR10+'
	String get hdr10Plus => 'HDR10+';

	/// en: 'Atmos'
	String get atmos => 'Atmos';

	/// en: 'Unwatched'
	String get unwatched => 'Unwatched';

	/// en: 'In progress'
	String get inProgress => 'In progress';

	/// en: 'Unmatched'
	String get unmatched => 'Unmatched';

	/// en: 'Duplicates'
	String get duplicates => 'Duplicates';

	/// en: 'Watched'
	String get watched => 'Watched';
}

// Path: unifiedCatalog.discovery.semantics
class TranslationsUnifiedCatalogDiscoverySemanticsEn {
	TranslationsUnifiedCatalogDiscoverySemanticsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: '${title}, ${count} titles'
	String section({required Object title, required Object count}) => '${title}, ${count} titles';

	/// en: '${position} of ${count}'
	String position({required Object position, required Object count}) => '${position} of ${count}';

	/// en: 'View all movies, opens the complete catalog'
	String get viewAllMovies => 'View all movies, opens the complete catalog';

	/// en: 'View all series, opens the complete catalog'
	String get viewAllSeries => 'View all series, opens the complete catalog';
}

// Path: assistant.memory.card
class TranslationsAssistantMemoryCardEn {
	TranslationsAssistantMemoryCardEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Shall I remember this?'
	String get rememberTitle => 'Shall I remember this?';

	/// en: 'Shall I replace this?'
	String get replaceTitle => 'Shall I replace this?';

	/// en: 'Shall I forget this?'
	String get forgetTitle => 'Shall I forget this?';

	/// en: 'Memory'
	String get memory => 'Memory';

	/// en: 'Category'
	String get category => 'Category';

	/// en: 'Goes away'
	String get disappears => 'Goes away';

	/// en: 'New'
	String get fresh => 'New';

	/// en: 'Remember'
	String get remember => 'Remember';

	/// en: 'Don't remember'
	String get notRemember => 'Don\'t remember';

	/// en: 'Replace'
	String get replace => 'Replace';

	/// en: 'Don't replace'
	String get notReplace => 'Don\'t replace';

	/// en: 'Forget'
	String get forget => 'Forget';

	/// en: 'Don't forget'
	String get notForget => 'Don\'t forget';
}

// Path: assistant.memory.categories
class TranslationsAssistantMemoryCategoriesEn {
	TranslationsAssistantMemoryCategoriesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Preferences'
	String get preference => 'Preferences';

	/// en: 'Not for me'
	String get dislike => 'Not for me';

	/// en: 'Household'
	String get household => 'Household';

	/// en: 'Viewing habits'
	String get habit => 'Viewing habits';

	/// en: 'Other'
	String get other => 'Other';
}

// Path: assistant.memory.screen
class TranslationsAssistantMemoryScreenEn {
	TranslationsAssistantMemoryScreenEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Memory'
	String get title => 'Memory';

	/// en: 'What Big P remembers about this profile'
	String get tileSubtitle => 'What Big P remembers about this profile';

	late final TranslationsAssistantMemoryScreenStatusEn status = TranslationsAssistantMemoryScreenStatusEn.internal(_root);
	late final TranslationsAssistantMemoryScreenSectionsEn sections = TranslationsAssistantMemoryScreenSectionsEn.internal(_root);

	/// en: 'Dig deeper'
	String get deeper => 'Dig deeper';

	/// en: 'Big P wrote this overview from ${n} memories.'
	String footer({required Object n}) => 'Big P wrote this overview from ${n} memories.';

	/// en: 'Big P wrote this overview from 1 memory.'
	String get footerOne => 'Big P wrote this overview from 1 memory.';

	/// en: 'Big P wrote this overview from ${n} of your ${m} memories.'
	String footerPartial({required Object n, required Object m}) => 'Big P wrote this overview from ${n} of your ${m} memories.';

	/// en: 'You manage the memories themselves from the menu.'
	String get footerManageMenu => 'You manage the memories themselves from the menu.';

	/// en: 'You manage the memories themselves under Manage memories.'
	String get footerManageList => 'You manage the memories themselves under Manage memories.';

	/// en: 'Children's ages are kept under Children's profile.'
	String get kidsAgesLine => 'Children\'s ages are kept under Children\'s profile.';

	/// en: 'Big P could not write the overview right now. These are your memories.'
	String get fallbackNote => 'Big P could not write the overview right now. These are your memories.';

	/// en: 'Ask or update'
	String get ask => 'Ask or update';

	/// en: 'Opens the keyboard or dictation'
	String get askTvHint => 'Opens the keyboard or dictation';

	/// en: 'Send'
	String get send => 'Send';

	/// en: 'Close answer'
	String get dismissAnswer => 'Close answer';

	/// en: 'Set up a model first under Settings, Big P.'
	String get needsSetup => 'Set up a model first under Settings, Big P.';

	/// en: 'Big P could not answer right now. Try again later.'
	String get askFailed => 'Big P could not answer right now. Try again later.';

	late final TranslationsAssistantMemoryScreenMenuEn menu = TranslationsAssistantMemoryScreenMenuEn.internal(_root);
	late final TranslationsAssistantMemoryScreenClearDialogEn clearDialog = TranslationsAssistantMemoryScreenClearDialogEn.internal(_root);
	late final TranslationsAssistantMemoryScreenOffEn off = TranslationsAssistantMemoryScreenOffEn.internal(_root);
	late final TranslationsAssistantMemoryScreenEmptyEn empty = TranslationsAssistantMemoryScreenEmptyEn.internal(_root);
	late final TranslationsAssistantMemoryScreenKidsEn kids = TranslationsAssistantMemoryScreenKidsEn.internal(_root);
	late final TranslationsAssistantMemoryScreenErrorEn error = TranslationsAssistantMemoryScreenErrorEn.internal(_root);
	late final TranslationsAssistantMemoryScreenListEn list = TranslationsAssistantMemoryScreenListEn.internal(_root);
	late final TranslationsAssistantMemoryScreenSourcesEn sources = TranslationsAssistantMemoryScreenSourcesEn.internal(_root);
	late final TranslationsAssistantMemoryScreenSheetEn sheet = TranslationsAssistantMemoryScreenSheetEn.internal(_root);
	late final TranslationsAssistantMemoryScreenCodesEn codes = TranslationsAssistantMemoryScreenCodesEn.internal(_root);
}

// Path: assistant.memory.sync
class TranslationsAssistantMemorySyncEn {
	TranslationsAssistantMemorySyncEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Sync via Pleya Server'
	String get title => 'Sync via Pleya Server';

	/// en: 'Stored on this device'
	String get local => 'Stored on this device';

	/// en: 'Syncing…'
	String get syncing => 'Syncing…';

	/// en: 'Changes waiting to sync'
	String get pending => 'Changes waiting to sync';

	/// en: 'Changes confirmed by the server'
	String get synced => 'Changes confirmed by the server';

	/// en: 'Server unavailable or account not permitted'
	String get unavailable => 'Server unavailable or account not permitted';

	/// en: 'Sync failed. Your local memories are retained.'
	String get error => 'Sync failed. Your local memories are retained.';

	/// en: 'Changes need your choice'
	String get conflict => 'Changes need your choice';

	/// en: 'Server memory changed after a reset or restore. Review before using it.'
	String get quarantine => 'Server memory changed after a reset or restore. Review before using it.';

	/// en: 'Choose your own Pleya Server account'
	String get account => 'Choose your own Pleya Server account';

	/// en: 'No eligible Pleya Server account is connected. Sign in to an updated server with your own account.'
	String get noAccount => 'No eligible Pleya Server account is connected. Sign in to an updated server with your own account.';

	/// en: 'Share these memories with ${account}'
	String preview({required Object account}) => 'Share these memories with ${account}';

	/// en: 'Existing server memories are retained. Household memories stay on this device. Only selected memories will be shared.'
	String get previewNote => 'Existing server memories are retained. Household memories stay on this device. Only selected memories will be shared.';

	/// en: 'Confirm and sync'
	String get connect => 'Confirm and sync';

	/// en: 'Sync now'
	String get refresh => 'Sync now';

	/// en: 'Disconnect'
	String get disconnect => 'Disconnect';

	/// en: 'Stop syncing this profile? Memories stay on this device and on the server.'
	String get disconnectNote => 'Stop syncing this profile? Memories stay on this device and on the server.';

	/// en: 'Review restored memories'
	String get reviewReset => 'Review restored memories';

	/// en: 'Use these server memories'
	String get acceptReset => 'Use these server memories';

	/// en: 'Confirm this server snapshot as the new basis. Old pending changes will not be uploaded automatically.'
	String get resetNote => 'Confirm this server snapshot as the new basis. Old pending changes will not be uploaded automatically.';

	/// en: 'This device'
	String get localVersion => 'This device';

	/// en: 'Server'
	String get serverVersion => 'Server';

	/// en: 'Keep this version'
	String get keepLocal => 'Keep this version';

	/// en: 'Use server version'
	String get keepServer => 'Use server version';

	/// en: 'Keep both'
	String get keepBoth => 'Keep both';

	/// en: 'Removed'
	String get deleted => 'Removed';

	/// en: 'Share'
	String get select => 'Share';

	/// en: 'Last confirmed: ${time}'
	String lastConfirmed({required Object time}) => 'Last confirmed: ${time}';

	/// en: 'This would store ${count} memories on this device. The limit is 200; remove memories before connecting.'
	String importLimit({required Object count}) => 'This would store ${count} memories on this device. The limit is 200; remove memories before connecting.';

	/// en: 'The server changed after you asked to erase memory. Review these facts and confirm erasing this server snapshot.'
	String get clearChanged => 'The server changed after you asked to erase memory. Review these facts and confirm erasing this server snapshot.';

	/// en: 'Erase these server memories'
	String get clearServer => 'Erase these server memories';

	/// en: 'Erase all memories for this profile and its linked Pleya Server account? Other connected devices receive the deletion when they reconnect.'
	String get clearEverywhere => 'Erase all memories for this profile and its linked Pleya Server account? Other connected devices receive the deletion when they reconnect.';
}

// Path: assistant.jobs.scanLibrary
class TranslationsAssistantJobsScanLibraryEn {
	TranslationsAssistantJobsScanLibraryEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Scan running'
	String get running => 'Scan running';

	/// en: 'Scan finished'
	String get done => 'Scan finished';

	/// en: 'Scan failed'
	String get failed => 'Scan failed';

	/// en: 'Scan still running in the background'
	String get background => 'Scan still running in the background';

	/// en: 'Scan: status can no longer be determined'
	String get unknown => 'Scan: status can no longer be determined';
}

// Path: assistant.jobs.retryJob
class TranslationsAssistantJobsRetryJobEn {
	TranslationsAssistantJobsRetryJobEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Job running'
	String get running => 'Job running';

	/// en: 'Job finished'
	String get done => 'Job finished';

	/// en: 'Job failed'
	String get failed => 'Job failed';

	/// en: 'Job still running in the background'
	String get background => 'Job still running in the background';

	/// en: 'Job: status can no longer be determined'
	String get unknown => 'Job: status can no longer be determined';
}

// Path: assistant.jobs.kinds
class TranslationsAssistantJobsKindsEn {
	TranslationsAssistantJobsKindsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Library scan'
	String get scan_library => 'Library scan';

	/// en: 'Storage check'
	String get storage_recheck_roots => 'Storage check';
}

// Path: assistant.confirm.titles
class TranslationsAssistantConfirmTitlesEn {
	TranslationsAssistantConfirmTitlesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Scan library'
	String get scanLibrary => 'Scan library';

	/// en: 'Refresh metadata'
	String get refreshMetadata => 'Refresh metadata';

	/// en: 'Cancel job'
	String get cancelJob => 'Cancel job';

	/// en: 'Retry job'
	String get retryJob => 'Retry job';

	/// en: 'Create user'
	String get createUser => 'Create user';

	/// en: 'Change access'
	String get setLibraryAccess => 'Change access';

	/// en: 'Remove user'
	String get removeUser => 'Remove user';

	/// en: 'Create home row'
	String get createHomeRow => 'Create home row';

	/// en: 'Create collection'
	String get createCollection => 'Create collection';

	/// en: 'Request title'
	String get requestTitle => 'Request title';

	/// en: 'Download episodes'
	String get downloadEpisodes => 'Download episodes';

	/// en: 'Download subtitle'
	String get downloadSubtitle => 'Download subtitle';

	/// en: 'Change playback'
	String get changePlayback => 'Change playback';
}

// Path: assistant.memory.screen.status
class TranslationsAssistantMemoryScreenStatusEn {
	TranslationsAssistantMemoryScreenStatusEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Just updated'
	String get updated => 'Just updated';

	/// en: 'Updated on ${date}'
	String updatedOn({required Object date}) => 'Updated on ${date}';

	/// en: 'Updating'
	String get writing => 'Updating';

	/// en: 'Off'
	String get off => 'Off';

	/// en: 'Still empty'
	String get empty => 'Still empty';

	/// en: 'Waiting for your choice'
	String get waiting => 'Waiting for your choice';

	/// en: 'List of memories'
	String get list => 'List of memories';

	/// en: 'Children's profile'
	String get kids => 'Children\'s profile';

	/// en: 'Not available'
	String get error => 'Not available';

	/// en: 'Big P is thinking'
	String get asking => 'Big P is thinking';
}

// Path: assistant.memory.screen.sections
class TranslationsAssistantMemoryScreenSectionsEn {
	TranslationsAssistantMemoryScreenSectionsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Overview'
	String get overview => 'Overview';

	/// en: 'Preferences'
	String get preference => 'Preferences';

	/// en: 'Not for you'
	String get dislike => 'Not for you';

	/// en: 'Household'
	String get household => 'Household';

	/// en: 'Viewing habits'
	String get habit => 'Viewing habits';

	/// en: 'Other'
	String get other => 'Other';
}

// Path: assistant.memory.screen.menu
class TranslationsAssistantMemoryScreenMenuEn {
	TranslationsAssistantMemoryScreenMenuEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Menu'
	String get open => 'Menu';

	/// en: 'Memory'
	String get title => 'Memory';

	/// en: 'Manage'
	String get management => 'Manage';

	/// en: 'Manage memories'
	String get manage => 'Manage memories';

	/// en: 'Use memory'
	String get use => 'Use memory';

	/// en: 'Use memory: On'
	String get useOn => 'Use memory: On';

	/// en: 'Use memory: Off'
	String get useOff => 'Use memory: Off';

	/// en: 'Big P remembers what you ask him to remember, for this profile. Memories stay on this device unless you explicitly connect them to your own Pleya Server account. With a cloud model, relevant memories go along with your question, and this profile's memories for the overview.'
	String get useNote => 'Big P remembers what you ask him to remember, for this profile. Memories stay on this device unless you explicitly connect them to your own Pleya Server account. With a cloud model, relevant memories go along with your question, and this profile\'s memories for the overview.';

	/// en: 'Write overview again'
	String get rewrite => 'Write overview again';

	/// en: 'Clear all memories'
	String get clear => 'Clear all memories';
}

// Path: assistant.memory.screen.clearDialog
class TranslationsAssistantMemoryScreenClearDialogEn {
	TranslationsAssistantMemoryScreenClearDialogEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Clear all memories?'
	String get title => 'Clear all memories?';

	/// en: 'Big P forgets everything he remembered about this profile. This cannot be undone.'
	String get body => 'Big P forgets everything he remembered about this profile. This cannot be undone.';

	/// en: 'Clear'
	String get confirm => 'Clear';
}

// Path: assistant.memory.screen.off
class TranslationsAssistantMemoryScreenOffEn {
	TranslationsAssistantMemoryScreenOffEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Memory is off.'
	String get title => 'Memory is off.';

	/// en: 'Big P remembers nothing and uses nothing. Existing memories are kept until you clear them.'
	String get body => 'Big P remembers nothing and uses nothing. Existing memories are kept until you clear them.';

	/// en: 'Turn memory on'
	String get turnOn => 'Turn memory on';
}

// Path: assistant.memory.screen.empty
class TranslationsAssistantMemoryScreenEmptyEn {
	TranslationsAssistantMemoryScreenEmptyEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'No memories yet.'
	String get title => 'No memories yet.';

	/// en: 'Tell Big P what he should know about you, for example: remember that I do not like horror.'
	String get body => 'Tell Big P what he should know about you, for example: remember that I do not like horror.';
}

// Path: assistant.memory.screen.kids
class TranslationsAssistantMemoryScreenKidsEn {
	TranslationsAssistantMemoryScreenKidsEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This is a children's profile.'
	String get title => 'This is a children\'s profile.';

	/// en: 'Big P uses no memory here. You can view and clear the memories.'
	String get body => 'Big P uses no memory here. You can view and clear the memories.';
}

// Path: assistant.memory.screen.error
class TranslationsAssistantMemoryScreenErrorEn {
	TranslationsAssistantMemoryScreenErrorEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'The memories cannot be read.'
	String get title => 'The memories cannot be read.';

	/// en: 'Nothing was changed. Try again.'
	String get body => 'Nothing was changed. Try again.';
}

// Path: assistant.memory.screen.list
class TranslationsAssistantMemoryScreenListEn {
	TranslationsAssistantMemoryScreenListEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Memories'
	String get title => 'Memories';

	/// en: 'Profile ${name}'
	String profile({required Object name}) => 'Profile ${name}';

	/// en: 'Search memories'
	String get search => 'Search memories';

	/// en: 'Search'
	String get searchTv => 'Search';

	/// en: 'Clear search'
	String get searchClear => 'Clear search';

	/// en: 'All'
	String get all => 'All';

	/// en: 'Memories'
	String get header => 'Memories';

	/// en: '${n} memories'
	String count({required Object n}) => '${n} memories';

	/// en: '1 memory'
	String get countOne => '1 memory';

	/// en: '${n} of ${m} memories'
	String countOf({required Object n, required Object m}) => '${n} of ${m} memories';

	/// en: 'No memories found.'
	String get none => 'No memories found.';

	/// en: 'From your children's profile'
	String get kidsHeader => 'From your children\'s profile';

	/// en: 'Children's ages'
	String get kidsAges => 'Children\'s ages';

	/// en: 'Managed under Children's profile'
	String get kidsAgesNote => 'Managed under Children\'s profile';

	/// en: 'and'
	String get and => 'and';

	/// en: 'Add memory'
	String get add => 'Add memory';
}

// Path: assistant.memory.screen.sources
class TranslationsAssistantMemoryScreenSourcesEn {
	TranslationsAssistantMemoryScreenSourcesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Asked by you'
	String get userExplicit => 'Asked by you';

	/// en: 'Proposed by Big P, confirmed by you'
	String get assistantConfirmed => 'Proposed by Big P, confirmed by you';

	/// en: 'Added by you'
	String get settingsManual => 'Added by you';
}

// Path: assistant.memory.screen.sheet
class TranslationsAssistantMemoryScreenSheetEn {
	TranslationsAssistantMemoryScreenSheetEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'Memory'
	String get title => 'Memory';

	/// en: 'Add memory'
	String get addTitle => 'Add memory';

	/// en: 'Text'
	String get text => 'Text';

	/// en: 'For example: I do not like horror'
	String get hint => 'For example: I do not like horror';

	/// en: 'Category'
	String get category => 'Category';

	/// en: 'Origin'
	String get source => 'Origin';

	/// en: 'Added on'
	String get created => 'Added on';

	/// en: 'Last changed'
	String get updated => 'Last changed';

	/// en: 'Do not store passwords or medical details.'
	String get privacy => 'Do not store passwords or medical details.';

	/// en: 'Delete memory?'
	String get deleteTitle => 'Delete memory?';

	/// en: 'Big P forgets this. This cannot be undone.'
	String get deleteBody => 'Big P forgets this. This cannot be undone.';

	/// en: 'On a children's profile you can view and clear memories, not change them.'
	String get readOnly => 'On a children\'s profile you can view and clear memories, not change them.';
}

// Path: assistant.memory.screen.codes
class TranslationsAssistantMemoryScreenCodesEn {
	TranslationsAssistantMemoryScreenCodesEn.internal(this._root);

	final Translations _root; // ignore: unused_field

	// Translations

	/// en: 'This memory is already there.'
	String get exists => 'This memory is already there.';

	/// en: 'Another memory already says this.'
	String get duplicate => 'Another memory already says this.';

	/// en: 'Type a sentence first.'
	String get empty => 'Type a sentence first.';

	/// en: 'Too long. A memory is one sentence of at most ${max} characters.'
	String tooLong({required Object max}) => 'Too long. A memory is one sentence of at most ${max} characters.';

	/// en: 'A memory is one line.'
	String get notSingleLine => 'A memory is one line.';

	/// en: 'This text holds characters that cannot be stored.'
	String get controlCharacters => 'This text holds characters that cannot be stored.';

	/// en: 'Children's ages belong under Children's profile, not in the memory.'
	String get ownedKidsAges => 'Children\'s ages belong under Children\'s profile, not in the memory.';

	/// en: 'A language preference is set under Language & subtitles, not in the memory.'
	String get ownedLanguage => 'A language preference is set under Language & subtitles, not in the memory.';

	/// en: 'The memory is full. Remove a memory first.'
	String get limitReached => 'The memory is full. Remove a memory first.';

	/// en: 'This memory no longer exists.'
	String get notFound => 'This memory no longer exists.';

	/// en: 'This profile was switched or removed. Nothing was changed.'
	String get profileGone => 'This profile was switched or removed. Nothing was changed.';

	/// en: 'Saving did not work. Nothing was changed.'
	String get storageFailed => 'Saving did not work. Nothing was changed.';
}

/// The flat map containing all translations for locale <en>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on Translations {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'states.emptyTitle' => 'Nothing here yet',
			'states.errorTitle' => 'Something went wrong',
			'states.offlineTitle' => 'You\'re offline',
			'states.offlineMessage' => 'Reconnect to load this content.',
			'app.title' => 'Pleya',
			'auth.signIn' => 'Sign in',
			'auth.signInWithPlex' => 'Sign in with Plex',
			'auth.showQRCode' => 'Show QR Code',
			'auth.authenticate' => 'Authenticate',
			'auth.authenticationTimeout' => 'Sign-in wasn\'t completed. Please try again.',
			'auth.scanQRToSignIn' => 'Scan this QR code to sign in',
			'auth.plexLinkInstructions' => ({required Object url}) => 'Or go to ${url} and enter this code:',
			'auth.preparingCode' => 'Getting a code…',
			'auth.checkingAccount' => 'Checking your account…',
			'auth.signingIn' => 'Signing in…',
			'auth.confirmAccountTitle' => ({required Object name}) => 'Sign in as ${name}?',
			'auth.confirmAccountHint' => 'Don\'t recognize this account? Choose Other account.',
			'auth.confirmAccountContinue' => 'Continue',
			'auth.otherAccount' => 'Other account',
			'auth.accountCheckFailed' => 'Couldn\'t check which account this is, so you\'re not signed in. Try again.',
			'auth.waitingForAuth' => 'Waiting for authentication...\nSign in from your browser.',
			'auth.useBrowser' => 'Use browser',
			'auth.or' => 'or',
			'auth.connectToJellyfin' => 'Connect to Jellyfin',
			'auth.useQuickConnect' => 'Use Quick Connect',
			'auth.quickConnectInstructions' => 'Open Quick Connect in Jellyfin and enter this code.',
			'auth.quickConnectWaiting' => 'Waiting for approval…',
			'auth.quickConnectCancel' => 'Cancel',
			'auth.quickConnectExpired' => 'Quick Connect expired. Try again.',
			'auth.chooseHowToSignIn' => 'Choose how to sign in',
			'auth.chooseHowToSignInDescription' => 'Pleya connects to your Plex or Jellyfin media server. Pick one to get started.',
			'auth.usingJellyfinInstead' => 'Using a Jellyfin server? Connect to Jellyfin instead',
			'auth.tryAgain' => 'Try again',
			'auth.plexTokenLabel' => 'Plex auth token',
			'auth.plexTokenHint' => 'Enter your plex.tv token',
			'auth.serviceNotReady' => 'Authentication service is not ready yet. Try again in a moment.',
			'auth.tagline' => 'Your media. Your way.',
			'common.cancel' => 'Cancel',
			'common.save' => 'Save',
			'common.close' => 'Close',
			'common.clear' => 'Clear',
			'common.reset' => 'Reset',
			'common.later' => 'Later',
			'common.submit' => 'Submit',
			'common.confirm' => 'Confirm',
			'common.retry' => 'Retry',
			'common.details' => 'Details',
			'common.logout' => 'Logout',
			'common.unknown' => 'Unknown',
			'common.refresh' => 'Refresh',
			'common.yes' => 'Yes',
			'common.no' => 'No',
			'common.delete' => 'Delete',
			'common.edit' => 'Edit',
			'common.shuffle' => 'Shuffle',
			'common.addTo' => 'Add to...',
			'common.createNew' => 'Create new',
			'common.connect' => 'Connect',
			'common.disconnect' => 'Disconnect',
			'common.play' => 'Play',
			'common.pause' => 'Pause',
			'common.resume' => 'Resume',
			'common.share' => 'Share',
			'common.error' => 'Error',
			'common.search' => 'Search',
			'common.home' => 'Home',
			'common.back' => 'Back',
			'common.settings' => 'Settings',
			'common.mute' => 'Mute',
			'common.ok' => 'OK',
			'common.off' => 'Off',
			'common.on' => 'On',
			'common.seasonNumber' => ({required Object number}) => 'Season ${number}',
			'common.episodeNumberTitle' => ({required Object number, required Object title}) => 'Episode ${number} - ${title}',
			'common.chapterNumber' => ({required Object number}) => 'Chapter ${number}',
			'common.reconnect' => 'Reconnect',
			'common.exit' => 'Exit',
			'common.viewAll' => 'View All',
			'common.checkingNetwork' => 'Checking network...',
			'common.refreshingServers' => 'Refreshing servers...',
			'common.loadingServers' => 'Loading servers...',
			'common.connectingToServers' => 'Connecting to servers...',
			'common.startingOfflineMode' => 'Starting offline mode...',
			'common.loading' => 'Loading...',
			'common.fullscreen' => 'Fullscreen',
			'common.exitFullscreen' => 'Exit fullscreen',
			'common.pressBackAgainToExit' => 'Press back again to exit',
			'common.decreaseValue' => ({required Object label}) => 'Decrease ${label}',
			'common.increaseValue' => ({required Object label}) => 'Increase ${label}',
			'common.timedOut' => 'This took too long. Please try again.',
			'common.online' => 'Online',
			'common.offline' => 'Offline',
			'screens.licenses' => 'Licenses',
			'screens.switchProfile' => 'Switch Profile',
			'screens.whoIsWatching' => 'Who\'s watching?',
			'screens.whoIsWatchingPhone' => 'Who\'s watching?',
			'screens.manageProfiles' => 'Manage profiles',
			'screens.subtitleStyling' => 'Subtitle Styling',
			'screens.mpvConfig' => 'mpv.conf',
			'screens.logs' => 'Logs',
			'update.available' => 'Update Available',
			'update.versionAvailable' => ({required Object version}) => 'Version ${version} is available',
			'update.currentVersion' => ({required Object version}) => 'Current: ${version}',
			'update.skipVersion' => 'Skip This Version',
			'update.viewRelease' => 'View Release',
			'update.latestVersion' => 'You are on the latest version',
			'update.checkFailed' => 'Failed to check for updates',
			'update.downloadHint' => ({required Object address}) => 'Go to ${address} in a browser and install the new version over this one.',
			'update.openDownloadPage' => 'Open Download Page',
			'update.openDownloadPageFailed' => ({required Object address}) => 'Could not open the page. Go to ${address} in a browser yourself.',
			'settings.privacy' => 'Privacy',
			'settings.showTraktDiscussions' => 'Show discussions from Trakt',
			'settings.shareActivity' => 'Share my activity',
			'settings.shareActivityDescription' => 'Others in the household see what you watched',
			'settings.shareActivityServer' => ({required Object server}) => 'Share my activity on ${server}',
			'settings.shareActivitySaveFailed' => 'Could not save this. Nothing changed.',
			'settings.shareActivityUnreadable' => 'Could not read this setting. Press to try again.',
			'settings.searchHint' => 'Search settings',
			'settings.urlLabel' => 'URL',
			'settings.title' => 'Settings',
			'settings.supportDeveloper' => 'Support Pleya',
			'settings.supportDeveloperDescription' => 'Donate via Liberapay to fund development',
			'settings.language' => 'Language',
			'settings.theme' => 'Theme',
			'settings.appearance' => 'Appearance',
			'settings.videoPlayback' => 'Video Playback',
			'settings.videoPlaybackDescription' => 'Configure playback behavior',
			'settings.advanced' => 'Advanced',
			'settings.episodePosterMode' => 'Episode Poster Style',
			'settings.seriesPoster' => 'Series Poster',
			'settings.seasonPoster' => 'Season Poster',
			'settings.episodeThumbnail' => 'Thumbnail',
			'settings.showHeroSectionDescription' => 'Display featured content carousel on home screen',
			'settings.secondsLabel' => 'Seconds',
			'settings.minutesLabel' => 'Minutes',
			'settings.secondsShort' => 's',
			'settings.minutesShort' => 'm',
			'settings.durationHint' => ({required Object min, required Object max}) => 'Enter duration (${min}-${max})',
			'settings.systemTheme' => 'System',
			'settings.lightTheme' => 'Light',
			'settings.darkTheme' => 'Dark',
			'settings.oledTheme' => 'OLED',
			'settings.libraryDensity' => 'Library Density',
			'settings.compact' => 'Compact',
			'settings.comfortable' => 'Comfortable',
			'settings.viewMode' => 'View Mode',
			'settings.gridView' => 'Grid',
			'settings.listView' => 'List',
			'settings.showHeroSection' => 'Show Hero Section',
			'settings.hoverExpandCards' => 'Hover-expand cards',
			'settings.hoverExpandCardsDescription' => 'Grow a preview card with quick actions when hovering a poster',
			'settings.continueWatchingAction' => 'Continue Watching Action',
			'settings.continueWatchingPlay' => 'Play',
			'settings.continueWatchingDetails' => 'Open Details',
			'settings.episodeAction' => 'Episode Action',
			'settings.episodePlay' => 'Play',
			'settings.episodeDetails' => 'Open Details',
			'settings.useGlobalHubs' => 'Use Home Layout',
			'settings.useGlobalHubsDescription' => 'Show unified home hubs. Otherwise use library recommendations.',
			'settings.showServerNameOnHubs' => 'Show Server Name on Hubs',
			'settings.showServerNameOnHubsDescription' => 'Always show server names in hub titles.',
			'settings.groupLibrariesByServer' => 'Group Libraries by Server',
			'settings.groupLibrariesByServerDescription' => 'Group sidebar libraries under each media server.',
			'settings.alwaysKeepSidebarOpen' => 'Always Keep Sidebar Open',
			'settings.alwaysKeepSidebarOpenDescription' => 'Sidebar stays expanded and content area adjusts to fit',
			'settings.showUnwatchedCount' => 'Show Unwatched Count',
			'settings.showUnwatchedCountDescription' => 'Display unwatched episode count on shows and seasons',
			'settings.showEpisodeNumberOnCards' => 'Show Episode Number on Cards',
			'settings.showEpisodeNumberOnCardsDescription' => 'Show season and episode number on episode cards',
			'settings.showSeasonPostersOnTabs' => 'Show Season Posters on Tabs',
			'settings.showSeasonPostersOnTabsDescription' => 'Show each season\'s poster above its tab',
			'settings.liquidGlass' => 'Liquid Glass',
			'settings.liquidGlassDescription' => 'Glass surfaces on the tab bar, player and buttons.',
			'settings.tvFullCardLayout' => 'Full TV Cards',
			'settings.tvFullCardLayoutDescription' => 'Use image-only TV cards with actor names overlaid',
			'settings.focusGlow' => 'Focus Glow',
			'settings.focusGlowDescription' => 'Draw a soft glow around the focused card',
			'settings.tvShowTitlesUnderPosters' => 'Show Titles Under Posters',
			'settings.tvShowTitlesUnderPostersDescription' => 'Print the title under each poster in the catalog',
			'settings.tvReduceMotion' => 'Reduce Motion',
			'settings.tvReduceMotionDescription' => 'Use instant cuts instead of crossfades and slides throughout the app',
			'settings.tvHeroClearLogo' => 'Show Logo on Featured Banner',
			'settings.tvHeroClearLogoDescription' => 'Show a title\'s logo on the home banner instead of its printed title',
			'settings.tvHeroAutoAdvance' => 'Rotate Featured Banner Automatically',
			'settings.tvHeroAutoAdvanceDescription' => 'Cycle through featured titles on their own after a few seconds',
			'settings.visualEffects' => 'Visual Effects',
			'settings.visualEffectsAuto' => 'Auto',
			'settings.visualEffectsAutoDescription' => 'Reduce effects automatically on low-power devices',
			'settings.visualEffectsFull' => 'Full',
			'settings.visualEffectsReduced' => 'Reduced',
			'settings.visualEffectsReducedDescription' => 'Fewer animations and lower-resolution artwork',
			'settings.hideSpoilers' => 'Hide Spoilers for Unwatched Episodes',
			'settings.hideSpoilersDescription' => 'Blur thumbnails and descriptions for unwatched episodes',
			'settings.playerBackend' => 'Player Backend',
			'settings.exoPlayer' => 'ExoPlayer (Recommended)',
			'settings.mpv' => 'mpv',
			'settings.hardwareDecoding' => 'Hardware Decoding',
			'settings.hardwareDecodingDescription' => 'Use hardware acceleration when available',
			'settings.bufferSize' => 'Buffer Size',
			'settings.bufferSizeMB' => ({required Object size}) => '${size}MB',
			'settings.bufferSizeAuto' => 'Auto (Recommended)',
			'settings.bufferSizeWarning' => ({required Object heap, required Object size}) => '${heap}MB memory available. A ${size}MB buffer may affect playback.',
			'settings.defaultQualityTitle' => 'Default Quality',
			'settings.defaultQualityDescription' => 'Used when starting playback. Lower values reduce bandwidth.',
			'settings.displayMaxResolutionTitle' => 'Maximum Resolution',
			'settings.displayMaxResolutionDescription' => 'Caps what this device asks a server for, even when the file is larger.',
			'settings.displayMaxResolutionNow' => ({required Object resolution}) => 'detected: ${resolution}',
			'settings.displayMaxResolutionOptions.auto' => 'Auto',
			'settings.displayMaxResolutionOptions.hd1080' => '1080p',
			'settings.displayMaxResolutionOptions.uhd2160' => '4K',
			'settings.displayMaxResolutionOptionDescriptions.auto' => 'Follow the display where the app can read it',
			'settings.displayMaxResolutionOptionDescriptions.hd1080' => 'Never ask for more than 1920x1080',
			'settings.displayMaxResolutionOptionDescriptions.uhd2160' => 'Never ask for more than 3840x2160',
			'settings.subtitleStyling' => 'Subtitle Styling',
			'settings.subtitleStylingDescription' => 'Customize subtitle appearance',
			'settings.smallSkipDuration' => 'Small Skip Duration',
			'settings.largeSkipDuration' => 'Large Skip Duration',
			'settings.rewindOnResume' => 'Rewind on Resume',
			'settings.secondsUnit' => ({required Object seconds}) => '${seconds} seconds',
			'settings.defaultSleepTimer' => 'Default Sleep Timer',
			'settings.minutesUnit' => ({required Object minutes}) => '${minutes} minutes',
			'settings.rememberTrackSelections' => 'Remember track selections per show/movie',
			'settings.rememberTrackSelectionsDescription' => 'Start the next episode in the audio and subtitle language you last picked by hand. Syncs to your other Apple devices via iCloud.',
			'settings.writeSeriesLanguageToServer' => 'Also save the language to Plex',
			'settings.writeSeriesLanguageToServerDescription' => 'Writes the language onto the show in Plex, so Android, Windows and the official Plex apps follow it too. Overwrites what you set by hand there.',
			'settings.showChapterMarkersOnTimeline' => 'Show chapter markers on seek bar',
			'settings.showChapterMarkersOnTimelineDescription' => 'Segment the seek bar at chapter boundaries',
			'settings.clickVideoTogglesPlayback' => 'Click on video to toggle play/pause',
			'settings.clickVideoTogglesPlaybackDescription' => 'Click video to play/pause instead of showing controls.',
			'settings.videoPlayerControls' => 'Video Player Controls',
			'settings.keyboardShortcuts' => 'Keyboard Shortcuts',
			'settings.keyboardShortcutsDescription' => 'Customize keyboard shortcuts',
			'settings.videoPlayerNavigation' => 'Video Player Navigation',
			'settings.videoPlayerNavigationDescription' => 'Use arrow keys to navigate video player controls',
			'settings.watchTogetherRelay' => 'Watch Together Relay',
			'settings.watchTogetherRelayDescription' => 'Set a custom relay. Everyone must use the same server.',
			'settings.watchTogetherRelayHint' => 'https://my-relay.example.com',
			'settings.crashReporting' => 'Crash Reporting',
			'settings.crashReportingDescription' => 'Send crash reports to help improve the app',
			'settings.debugLogging' => 'Debug Logging',
			'settings.debugLoggingDescription' => 'Enable detailed logging for troubleshooting',
			'settings.viewLogs' => 'View Logs',
			'settings.viewLogsDescription' => 'View application logs',
			'settings.clearCache' => 'Clear Cache',
			'settings.clearCacheDescription' => 'Clear cached images and data. Content may load slower.',
			'settings.clearCacheSuccess' => 'Cache cleared successfully',
			'settings.resetSettings' => 'Reset Settings',
			'settings.resetSettingsDescription' => 'Restore default settings. This can\'t be undone.',
			'settings.resetSettingsSuccess' => 'Settings reset successfully',
			'settings.backup' => 'Backup',
			'settings.exportSettings' => 'Export Settings',
			'settings.exportSettingsDescription' => 'Save your preferences to a file',
			'settings.exportSettingsSuccess' => 'Settings exported',
			'settings.exportSettingsFailed' => 'Could not export settings',
			'settings.importSettings' => 'Import Settings',
			'settings.importSettingsDescription' => 'Restore preferences from a file',
			'settings.importSettingsConfirm' => 'This will replace your current settings. Continue?',
			'settings.importSettingsSuccess' => 'Settings imported',
			'settings.importSettingsFailed' => 'Could not import settings',
			'settings.importSettingsInvalidFile' => 'This file isn\'t a valid Pleya settings export',
			'settings.importSettingsNoUser' => 'Sign in before importing settings',
			'settings.icloudSync' => 'Sync Settings via iCloud',
			'settings.icloudSyncDescription' => 'Keep your preferences in sync across your Apple devices',
			'settings.icloudSyncUnavailable' => 'Sign in to iCloud on this device to sync settings',
			'settings.icloudSyncEnableFailed' => 'Could not turn on iCloud settings sync',
			'settings.icloudSyncLegacyPeer' => 'Another Apple device is still on an older Pleya version, so settings are not being shared with it. Update Pleya everywhere to sync again.',
			'settings.icloudSyncStatusSyncing' => 'Syncing…',
			'settings.icloudSyncStatusLastSent' => ({required Object time}) => 'Last sent to iCloud at ${time}',
			'settings.icloudSyncStatusError' => 'Could not reach iCloud. Your settings are saved on this device.',
			'settings.icloudSyncStatusQuota' => 'iCloud has no room left for settings, so not everything is being sent.',
			'settings.icloudSyncStatusOversize' => 'Some settings are too large to send and stay on this device.',
			'settings.shortcutsReset' => 'Shortcuts reset to defaults',
			'settings.about' => 'About',
			'settings.aboutDescription' => 'App information and licenses',
			'settings.updates' => 'Updates',
			'settings.updateAvailable' => 'Update Available',
			'settings.checkForUpdates' => 'Check for Updates',
			'settings.autoCheckUpdatesOnStartup' => 'Automatically check for updates on startup',
			'settings.autoCheckUpdatesOnStartupDescription' => 'Notify when an update is available at launch',
			'settings.validationErrorEnterNumber' => 'Please enter a valid number',
			'settings.validationErrorDuration' => ({required Object min, required Object max, required Object unit}) => 'Duration must be between ${min} and ${max} ${unit}',
			'settings.shortcutAlreadyAssigned' => ({required Object action}) => 'Shortcut already assigned to ${action}',
			'settings.shortcutUpdated' => ({required Object action}) => 'Shortcut updated for ${action}',
			'settings.autoSkip' => 'Auto Skip',
			'settings.autoSkipIntro' => 'Auto Skip Intro',
			'settings.autoSkipIntroDescription' => 'Automatically skip intro markers in episodes after a few seconds',
			'settings.autoSkipCredits' => 'Auto Skip Credits',
			'settings.autoSkipCreditsDescription' => 'Automatically skip credits and play next episode',
			'settings.forceSkipMarkerFallback' => 'Force Fallback Markers',
			'settings.forceSkipMarkerFallbackDescription' => 'Use chapter title patterns even when Plex has markers',
			'settings.autoSkipDelay' => 'Auto Skip Delay',
			'settings.autoSkipDelayDescription' => ({required Object seconds}) => 'Wait ${seconds} seconds before auto-skipping',
			'settings.introPattern' => 'Intro Marker Pattern',
			'settings.introPatternDescription' => 'Regex pattern to match intro markers in chapter titles',
			'settings.creditsPattern' => 'Credits Marker Pattern',
			'settings.creditsPatternDescription' => 'Regex pattern to match credits markers in chapter titles',
			'settings.invalidRegex' => 'Invalid regular expression',
			'settings.downloads' => 'Downloads',
			'settings.downloadsDescription' => 'Storage location, WiFi-only, auto-remove',
			'settings.downloadLocationDescription' => 'Choose where to store downloaded content',
			'settings.downloadLocationDefault' => 'Default (App Storage)',
			'settings.downloadLocationCustom' => 'Custom Location',
			'settings.selectFolder' => 'Select Folder',
			'settings.resetToDefault' => 'Reset to Default',
			'settings.currentPath' => ({required Object path}) => 'Current: ${path}',
			'settings.downloadLocationChanged' => 'Download location changed',
			'settings.downloadLocationReset' => 'Download location reset to default',
			'settings.downloadLocationInvalid' => 'Selected folder is not writable',
			'settings.downloadLocationSelectError' => 'Failed to select folder',
			'settings.downloadOnWifiOnly' => 'Download on WiFi only',
			'settings.downloadOnWifiOnlyDescription' => 'Prevent downloads when on cellular data',
			'settings.autoRemoveWatchedDownloads' => 'Auto-remove watched downloads',
			'settings.autoRemoveWatchedDownloadsDescription' => 'Delete watched downloads automatically',
			'settings.cellularDownloadBlocked' => 'Downloads are blocked on cellular. Use WiFi or change the setting.',
			'settings.maxVolume' => 'Maximum Volume',
			'settings.maxVolumeDescription' => 'Allow volume boost above 100% for quiet media',
			'settings.maxVolumePercent' => ({required Object percent}) => '${percent}%',
			'settings.discordRichPresence' => 'Discord Rich Presence',
			'settings.discordRichPresenceDescription' => 'Show what you\'re watching on Discord',
			'settings.trakt' => 'Trakt',
			'settings.traktDescription' => 'Sync watch history with Trakt',
			'settings.trackers' => 'Trackers',
			'settings.trackersDescription' => 'Sync progress to Trakt, MyAnimeList, AniList, and Simkl',
			'settings.requests' => 'Requests',
			'settings.requestsDescription' => 'Request movies and shows via Jellyseerr or Overseerr',
			'settings.libraryVisibility' => 'Library Visibility',
			'settings.libraryVisibilityDescription' => 'Choose which libraries appear in the menu',
			'settings.homeLayout' => 'Home Layout',
			'settings.homeLayoutDescription' => 'Reorder or hide the rows on the home screen',
			'settings.homeLayoutEmpty' => 'Open the home screen once so the rows can be loaded',
			'settings.homeLayoutMoveUp' => 'Move up',
			'settings.homeLayoutMoveDown' => 'Move down',
			'settings.companionRemoteServer' => 'Companion Remote Server',
			'settings.companionRemoteServerDescription' => 'Allow mobile devices on your network to control this app',
			'settings.pleyaFlyReceive' => 'Receive Pleya Fly',
			'settings.pleyaFlyReceiveDescription' => 'An Apple TV can hand its playback to this device. Pleya has to be open.',
			'settings.autoPip' => 'Auto Picture-in-Picture',
			'settings.autoPipDescription' => 'Enter picture-in-picture when leaving during playback',
			'settings.matchContentFrameRate' => 'Match Content Frame Rate',
			'settings.matchContentFrameRateDescription' => 'Match display refresh rate to video content',
			'settings.matchRefreshRate' => 'Match Refresh Rate',
			'settings.matchRefreshRateDescription' => 'Match display refresh rate in fullscreen',
			'settings.matchDynamicRange' => 'Match Dynamic Range',
			'settings.matchDynamicRangeDescription' => 'Switch HDR on for HDR content, then back to SDR',
			'settings.displaySwitchDelay' => 'Display Switch Delay',
			'settings.tunneledPlayback' => 'Tunneled Playback',
			'settings.tunneledPlaybackDescription' => 'Use video tunneling. Disable if HDR playback shows black video.',
			'settings.dvConversionMode' => 'Dolby Vision Conversion',
			'settings.dvConversionModeDescription' => 'Choose how ExoPlayer handles Dolby Vision Profile 7 files.',
			'settings.dvConversionAuto' => 'Auto',
			'settings.dvConversionNative' => 'Native / Disabled',
			'settings.dvConversionDv81' => 'P7 → P8.1',
			'settings.dvConversionHevcStrip' => 'P7 → HEVC',
			'settings.dvConversionAutoDescription' => 'Use device capability detection and normal fallback behavior',
			'settings.dvConversionNativeDescription' => 'Force native DV7 and suppress DV conversion retry',
			'settings.dvConversionDv81Description' => 'Force inline RPU conversion to Dolby Vision profile 8.1',
			'settings.dvConversionHevcStripDescription' => 'Strip Dolby Vision RPU/EL layers and present plain HEVC',
			'settings.requireProfileSelectionOnOpen' => 'Ask for profile on app open',
			'settings.requireProfileSelectionOnOpenDescription' => 'Show profile selection every time the app is opened',
			'settings.forceTvMode' => 'Force TV mode',
			'settings.forceTvModeDescription' => 'Force TV layout. For devices that don\'t auto-detect. Requires restart.',
			'settings.startInFullscreen' => 'Start in fullscreen',
			'settings.startInFullscreenDescription' => 'Open Pleya in fullscreen mode at launch',
			'settings.exitFullscreenOnPlayerClose' => 'Exit fullscreen on player close',
			'settings.exitFullscreenOnPlayerCloseDescription' => 'Automatically exit fullscreen when closing the video player',
			'settings.autoHidePerformanceOverlay' => 'Auto-Hide Performance Overlay',
			'settings.autoHidePerformanceOverlayDescription' => 'Fade the performance overlay with the playback controls',
			'settings.showNavBarLabels' => 'Show Navigation Bar Labels',
			'settings.showNavBarLabelsDescription' => 'Display text labels under navigation bar icons',
			'settings.startupSection' => 'Startup Section',
			'settings.startupSectionDescription' => 'Choose which section Pleya opens to when it starts',
			'settings.liveTvDefaultFavorites' => 'Default to Favorite Channels',
			'settings.liveTvDefaultFavoritesDescription' => 'Show only favorite channels when opening Live TV',
			'settings.display' => 'Display',
			'settings.homeScreen' => 'Home Screen',
			'settings.navigation' => 'Navigation',
			'settings.window' => 'Window',
			'settings.content' => 'Content',
			'settings.player' => 'Player',
			'settings.seekAndTiming' => 'Seek & Timing',
			'settings.audio' => 'Audio',
			'settings.audioSyncOffsetDescription' => 'Shift audio relative to video for every title',
			'settings.behavior' => 'Behavior',
			'settings.personalizedRecommendations' => 'Personalized recommendations',
			'settings.personalizedRecommendationsDescription' => 'Learn your taste on this device to suggest Top Picks and more. Nothing leaves your device.',
			'settings.sectionLibrary' => 'App & playback',
			'settings.sectionIntegrations' => 'Integrations',
			'search.hint' => 'Search movies, shows, music...',
			'search.tryDifferentTerm' => 'Try a different search term',
			'search.searchYourMedia' => 'Search your media',
			'search.enterTitleActorOrKeyword' => 'Enter a title, actor, or keyword',
			'search.recentSearches' => 'Recent searches',
			'search.clearHistory' => 'Clear',
			'search.filters.all' => 'All',
			'search.filters.movies' => 'Movies',
			'search.filters.shows' => 'Shows',
			'search.filters.episodes' => 'Episodes',
			'search.filters.people' => 'People',
			'search.filters.other' => 'Other',
			'search.errorTitle' => 'Search failed',
			'search.errorNetwork' => 'Couldn\'t reach your servers. Check your connection and try again.',
			'search.noServersTitle' => 'No servers available',
			'search.noServersBody' => 'Add or connect a server to search your media.',
			'search.voiceSearch' => 'Voice search',
			'search.resultCount' => ({required Object count}) => '${count} results',
			'search.oneResult' => '1 result',
			'search.noResultsShort' => 'no results',
			'search.nothingOnServersTitle' => 'Nothing found on your servers',
			'search.nothingOnServersBody' => ({required Object count}) => 'None of your ${count} media servers has a title like this.',
			'search.nothingOnOneServerBody' => 'Your media server has no title like this.',
			'search.resultsIncomplete' => 'These results may be incomplete. What you are looking for may still be there.',
			'search.searchOnRequests' => 'Search on Requests',
			'hotkeys.setShortcutFor' => ({required Object actionName}) => 'Set Shortcut for ${actionName}',
			'hotkeys.clearShortcut' => 'Clear shortcut',
			'hotkeys.noShortcutSet' => 'No shortcut set',
			'hotkeys.currentShortcut' => 'Current shortcut:',
			'hotkeys.actions.playPause' => 'Play/Pause',
			'hotkeys.actions.volumeUp' => 'Volume Up',
			'hotkeys.actions.volumeDown' => 'Volume Down',
			'hotkeys.actions.seekForward' => ({required Object seconds}) => 'Seek Forward (${seconds}s)',
			'hotkeys.actions.seekBackward' => ({required Object seconds}) => 'Seek Backward (${seconds}s)',
			'hotkeys.actions.fullscreenToggle' => 'Toggle Fullscreen',
			'hotkeys.actions.muteToggle' => 'Toggle Mute',
			'hotkeys.actions.subtitleToggle' => 'Toggle Subtitles',
			'hotkeys.actions.audioTrackNext' => 'Next Audio Track',
			'hotkeys.actions.subtitleTrackNext' => 'Next Subtitle Track',
			'hotkeys.actions.chapterNext' => 'Next Chapter',
			'hotkeys.actions.chapterPrevious' => 'Previous Chapter',
			'hotkeys.actions.episodeNext' => 'Next Episode',
			'hotkeys.actions.episodePrevious' => 'Previous Episode',
			'hotkeys.actions.speedIncrease' => 'Increase Speed',
			'hotkeys.actions.speedDecrease' => 'Decrease Speed',
			'hotkeys.actions.speedReset' => 'Reset Speed',
			'hotkeys.actions.zoomIn' => 'Zoom In',
			'hotkeys.actions.zoomOut' => 'Zoom Out',
			'hotkeys.actions.zoomReset' => 'Reset Zoom',
			'hotkeys.actions.subSeekNext' => 'Seek to Next Subtitle',
			'hotkeys.actions.subSeekPrev' => 'Seek to Previous Subtitle',
			'hotkeys.actions.shaderToggle' => 'Toggle Shaders',
			'hotkeys.actions.skipMarker' => 'Skip Intro/Credits',
			'hotkeys.actions.screenshot' => 'Take Screenshot',
			'fileInfo.title' => 'File Info',
			'fileInfo.video' => 'Video',
			'fileInfo.audio' => 'Audio',
			'fileInfo.file' => 'File',
			'fileInfo.advanced' => 'Advanced',
			'fileInfo.codec' => 'Codec',
			'fileInfo.resolution' => 'Resolution',
			'fileInfo.bitrate' => 'Bitrate',
			'fileInfo.frameRate' => 'Frame Rate',
			'fileInfo.aspectRatio' => 'Aspect Ratio',
			'fileInfo.profile' => 'Profile',
			'fileInfo.bitDepth' => 'Bit Depth',
			'fileInfo.colorSpace' => 'Color Space',
			'fileInfo.colorRange' => 'Color Range',
			'fileInfo.colorPrimaries' => 'Color Primaries',
			'fileInfo.chromaSubsampling' => 'Chroma Subsampling',
			'fileInfo.channels' => 'Channels',
			'fileInfo.subtitles' => 'Subtitles',
			'fileInfo.overallBitrate' => 'Overall Bitrate',
			'fileInfo.path' => 'Path',
			'fileInfo.size' => 'Size',
			'fileInfo.container' => 'Container',
			'fileInfo.duration' => 'Duration',
			'fileInfo.optimizedForStreaming' => 'Optimized for Streaming',
			'fileInfo.has64bitOffsets' => '64-bit Offsets',
			'detailActions.watchlist' => 'Watchlist',
			'detailActions.trailer' => 'Trailer',
			'detailActions.watched' => 'Watched',
			'detailActions.download' => 'Download',
			'detailActions.more' => 'More',
			'detailActions.timeLeft' => ({required Object time}) => '${time} left',
			'mediaMenu.addToPlaylistOrCollection' => 'Add to Playlist / Collection',
			'mediaMenu.addToPlaylist' => 'Add to Playlist',
			'mediaMenu.watch' => 'Watch',
			'mediaMenu.manage' => 'Manage',
			'mediaMenu.moreWaysToWatch' => 'More Ways to Watch',
			'mediaMenu.markAsWatched' => 'Mark as Watched',
			'mediaMenu.markAsUnwatched' => 'Mark as Unwatched',
			'mediaMenu.removeFromContinueWatching' => 'Remove from Continue Watching',
			'mediaMenu.hideFromContinueWatching' => 'Hide from Continue Watching',
			'mediaMenu.cwScopeThisDevice' => 'On this device only',
			'mediaMenu.cwScopeAllSources' => 'On all sources',
			'mediaMenu.cwScopeMixed' => ({required Object server, required Object local}) => '${server} on the server, ${local} here only',
			'mediaMenu.cwScopePartlyLocal' => 'Partly on this device only',
			'mediaMenu.viewDetails' => 'View details',
			'mediaMenu.goToSeries' => 'Go to series',
			'mediaMenu.shufflePlay' => 'Shuffle Play',
			'mediaMenu.shuffleNotAvailableOffline' => 'Shuffle not available offline',
			'mediaMenu.fileInfo' => 'File Info',
			'mediaMenu.deleteFromServer' => 'Delete from server',
			'mediaMenu.confirmDelete' => 'Delete this media and its files from your server?',
			'mediaMenu.deleteMultipleWarning' => 'This includes all episodes and their files.',
			'mediaMenu.pleyaServerDeletesFiles' => 'Pleya Server erases the files from its storage. This cannot be undone.',
			'mediaMenu.pleyaDeletionDisabled' => 'File deletion is switched off on this Pleya Server. Nothing was deleted.',
			'mediaMenu.pleyaDeletionReadOnly' => 'The storage of this title is mounted read-only on Pleya Server. Nothing was deleted.',
			'mediaMenu.pleyaDeletionRootOverlap' => 'The folder of this title is also part of another library. Nothing was deleted.',
			'mediaMenu.pleyaDeletionScanInProgress' => 'Pleya Server is scanning this library. Nothing was deleted; try again after the scan.',
			'mediaMenu.pleyaDeletionStorageUnavailable' => 'Pleya Server cannot reach the storage of this title right now. Nothing was deleted.',
			'mediaMenu.pleyaDeletionIncomplete' => ({required Object removed, required Object paths}) => 'Not everything was deleted: ${removed} files removed. These stayed: ${paths}',
			'mediaMenu.mediaDeletedSuccessfully' => 'Media item deleted successfully',
			'mediaMenu.mediaFailedToDelete' => 'Failed to delete media item',
			'mediaMenu.plexDeletionDisabled' => 'Plex refused the deletion. Enable ‘Allow media deletion’ in Plex server settings and try again.',
			'mediaMenu.plexDeletionFilesNotRemovable' => 'Plex could not delete this. Check on the server that Plex is allowed to delete the files (folder permissions, drive available).',
			'mediaMenu.plexDeletionRefusedUnknown' => 'Plex refused the deletion. Check that ‘Allow media deletion’ is enabled in Plex server settings and that Plex is allowed to delete the files (folder permissions, drive available).',
			'mediaMenu.deletionForbidden' => 'The server refused the delete: this account may not delete media there. Allow deletion for this account in the server settings (in Jellyfin and Emby: ‘Allow media deletion’) and try again.',
			'mediaMenu.plexDeletionForbidden' => 'Plex refused the delete: this account may not delete media on this server. Delete it from the account that owns the server.',
			'mediaMenu.deleteServerGone' => 'This item\'s server is not connected. Nothing was deleted.',
			'mediaMenu.rate' => 'Rate',
			'mediaMenu.playFromBeginning' => 'Play from Beginning',
			'mediaMenu.playVersion' => 'Play Version...',
			'rateSheet.title' => 'Rate',
			_ => null,
		} ?? switch (path) {
			'rateSheet.server' => 'Server',
			'rateSheet.starValue' => ({required Object rating}) => '${rating} / 5',
			'rateSheet.scoreValue' => ({required Object score}) => '${score} / 10',
			'rateSheet.setScore' => 'Set a score',
			'rateSheet.notRated' => 'Not rated',
			'rateSheet.liked' => 'Liked',
			'rateSheet.notLiked' => 'Not liked',
			'rateSheet.saved' => 'Saved',
			'rateSheet.notAvailable' => 'No match found',
			'rateSheet.noConnectedTrackers' => 'Connect a tracker in Settings to rate there.',
			'accessibility.scrollCrown' => 'Scroll through the page',
			'accessibility.mediaCardMovie' => ({required Object title}) => '${title}, movie',
			'accessibility.mediaCardShow' => ({required Object title}) => '${title}, TV show',
			'accessibility.mediaCardEpisode' => ({required Object title, required Object episodeInfo}) => '${title}, ${episodeInfo}',
			'accessibility.mediaCardSeason' => ({required Object title, required Object seasonInfo}) => '${title}, ${seasonInfo}',
			'accessibility.mediaCardWatched' => 'watched',
			'accessibility.mediaCardPartiallyWatched' => ({required Object percent}) => '${percent} percent watched',
			'accessibility.mediaCardUnwatched' => 'unwatched',
			'accessibility.tapToPlay' => 'Tap to play',
			'tooltips.shufflePlay' => 'Shuffle play',
			'tooltips.playTrailer' => 'Play trailer',
			'tooltips.markAsWatched' => 'Mark as watched',
			'tooltips.markAsUnwatched' => 'Mark as unwatched',
			'videoControls.audioLabel' => 'Audio',
			'videoControls.subtitlesLabel' => 'Subtitles',
			'videoControls.subtitlesPreparing' => 'Preparing subtitles',
			'videoControls.subtitlesPrepareFailed' => 'Subtitles could not be prepared',
			'videoControls.subtitlesPrepareRetry' => 'Retry',
			'videoControls.resetToZero' => 'Reset to 0ms',
			'videoControls.addTime' => ({required Object amount, required Object unit}) => '+${amount}${unit}',
			'videoControls.minusTime' => ({required Object amount, required Object unit}) => '-${amount}${unit}',
			'videoControls.playsLater' => ({required Object label}) => '${label} plays later',
			'videoControls.playsEarlier' => ({required Object label}) => '${label} plays earlier',
			'videoControls.noOffset' => 'No offset',
			'videoControls.letterbox' => 'Letterbox',
			'videoControls.fillScreen' => 'Fill screen',
			'videoControls.stretch' => 'Stretch',
			'videoControls.lockRotation' => 'Lock rotation',
			'videoControls.unlockRotation' => 'Unlock rotation',
			'videoControls.timerActive' => 'Timer Active',
			'videoControls.playbackRateNormal' => 'Normal',
			'videoControls.sleepTimerActive' => ({required Object remaining}) => 'Active (${remaining})',
			'videoControls.playbackWillPauseIn' => ({required Object duration}) => 'Playback will pause in ${duration}',
			'videoControls.sleepTimerEndOfVideo' => 'End of current video',
			'videoControls.sleepTimerStopAtHeader' => 'Stop at',
			'videoControls.sleepTimerDurationHeader' => 'Timer',
			'videoControls.playbackWillPauseAtEnd' => 'Playback will pause at the end of this video',
			'videoControls.stillWatching' => 'Still watching?',
			'videoControls.pausingIn' => ({required Object seconds}) => 'Pausing in ${seconds}s',
			'videoControls.continueWatching' => 'Continue',
			'videoControls.autoPlayNext' => 'Auto-Play Next',
			'videoControls.playNext' => 'Play Next',
			'videoControls.nextEpisode' => 'Next Episode',
			'videoControls.skipIntro' => 'Skip Intro',
			'videoControls.skipCredits' => 'Skip Credits',
			'videoControls.playButton' => 'Play',
			'videoControls.pauseButton' => 'Pause',
			'videoControls.seekBackwardButton' => ({required Object seconds}) => 'Seek backward ${seconds} seconds',
			'videoControls.seekForwardButton' => ({required Object seconds}) => 'Seek forward ${seconds} seconds',
			'videoControls.previousButton' => 'Previous episode',
			'videoControls.nextButton' => 'Next episode',
			'videoControls.previousChapterButton' => 'Previous chapter',
			'videoControls.nextChapterButton' => 'Next chapter',
			'videoControls.muteButton' => 'Mute',
			'videoControls.unmuteButton' => 'Unmute',
			'videoControls.settingsButton' => 'Playback Settings',
			'videoControls.tracksButton' => 'Audio & Subtitles',
			'videoControls.tracksPanel.button' => 'Audio, subtitles and quality',
			'videoControls.tracksPanel.size' => 'Size',
			'videoControls.tracksPanel.sizeExtraSmall' => 'Extra small',
			'videoControls.tracksPanel.sizeSmall' => 'Small',
			'videoControls.tracksPanel.sizeMedium' => 'Medium',
			'videoControls.tracksPanel.sizeLarge' => 'Large',
			'videoControls.tracksPanel.sizeExtraLarge' => 'Extra large',
			'videoControls.tracksPanel.delay' => 'Delay',
			'videoControls.tracksPanel.originalOnly' => 'This source only plays in original quality',
			'videoControls.tracksPanel.loading' => 'Loading tracks',
			'videoControls.chaptersButton' => 'Chapters',
			'videoControls.versionsButton' => 'Video versions',
			'videoControls.versionQualityButton' => 'Version & Quality',
			'videoControls.versionColumnHeader' => 'Version',
			'videoControls.qualityColumnHeader' => 'Quality',
			'videoControls.qualityOriginal' => 'Original',
			'videoControls.qualityPresetLabel' => ({required Object resolution, required Object bitrate}) => '${resolution}p ${bitrate} Mbps',
			'videoControls.qualityBandwidthEstimate' => ({required Object bitrate}) => '~${bitrate} Mbps',
			'videoControls.transcodeUnavailableFallback' => 'Transcoding unavailable — playing original quality',
			'videoControls.pipButton' => 'Picture-in-Picture mode',
			'videoControls.aspectRatioButton' => 'Aspect ratio',
			'videoControls.ambientLighting' => 'Ambient lighting',
			'videoControls.ambientIntensitySubtle' => 'Subtle',
			'videoControls.ambientIntensityBalanced' => 'Balanced',
			'videoControls.ambientIntensityBright' => 'Bright',
			'videoControls.tvPanel.information' => 'Information',
			'videoControls.tvPanel.audio' => 'Audio',
			'videoControls.tvPanel.tracks' => 'Tracks',
			'videoControls.tvPanel.options' => 'Options',
			'videoControls.tvPanel.more' => 'More…',
			'videoControls.tvPanel.video' => 'Video',
			'videoControls.tvPanel.display' => 'Display',
			'videoControls.tvPanel.playback' => 'Playback',
			'videoControls.tvPanel.output' => 'Output',
			'videoControls.tvPanel.styleAndTiming' => 'Style and timing',
			'videoControls.tvPanel.volumeBoost' => 'Volume boost',
			'videoControls.tvPanel.volumeBoostHint' => 'For quiet titles; boosts Pleya\'s own sound',
			'videoControls.tvPanel.volumeBoostStep' => ({required Object percent}) => '+${percent}%',
			'videoControls.tvPanel.paused' => 'Paused',
			'videoControls.tvPanel.passthroughSetsLevel' => 'Dolby passthrough is running; your receiver sets the level',
			'videoControls.tvPanel.chaptersOf' => ({required Object current, required Object total}) => '${current} of ${total}',
			'videoControls.tvPanel.textSize' => 'Text size',
			'videoControls.tvPanel.textSizeHint' => 'Visible in the picture right away',
			'videoControls.tvPanel.textSizeExtraSmall' => 'Extra small',
			'videoControls.tvPanel.textSizeSmall' => 'Small',
			'videoControls.tvPanel.textSizeNormal' => 'Normal',
			'videoControls.tvPanel.textSizeLarge' => 'Large',
			'videoControls.tvPanel.textSizeExtraLarge' => 'Extra large',
			'videoControls.tvPanel.background' => 'Background',
			'videoControls.tvPanel.backgroundHint' => 'Black box behind the text',
			'videoControls.tvPanel.allStyleSettings' => 'All style settings',
			'videoControls.tvPanel.allStyleSettingsPath' => 'My Pleya ▸ Settings ▸ Subtitle style · colour, border, position, bold',
			'videoControls.tvPanel.offset' => 'Offset',
			'videoControls.tvPanel.syncStepHint' => 'Left and right 100 ms per step · hold to keep stepping',
			'videoControls.tvPanel.syncKeepsForAllTitles' => 'Stays for every title until you reset it',
			'videoControls.tvPanel.hint' => 'Choosing applies right away · Select opens a value row · Menu closes the panel',
			'videoControls.tvPanel.hintValueRow' => 'Left and right step the value · Select or Menu is done',
			'videoControls.tvPanel.hintBack' => 'Menu goes back',
			'videoControls.tvPanel.sleepActive' => 'Sleep timer running',
			'videoControls.tvPanel.sleepActiveHint' => ({required Object time, required Object remaining}) => 'Pauses at ${time} · ${remaining} left',
			'videoControls.tvPanel.sleepAfter' => 'After a time',
			'videoControls.tvPanel.sleepEndOfNextEpisode' => 'End of the next episode',
			'videoControls.tvPanel.shadersNone' => 'None',
			'videoControls.fullscreenButton' => 'Enter fullscreen',
			'videoControls.exitFullscreenButton' => 'Exit fullscreen',
			'videoControls.alwaysOnTopButton' => 'Always on top',
			'videoControls.rotationLockButton' => 'Rotation lock',
			'videoControls.lockScreen' => 'Lock screen',
			'videoControls.screenLockButton' => 'Screen lock',
			'videoControls.longPressToUnlock' => 'Long press to unlock',
			'videoControls.timelineSlider' => 'Video timeline',
			'videoControls.volumeSlider' => 'Volume level',
			'videoControls.volumeHandledByDevice' => 'Volume is controlled by your audio device during passthrough',
			'videoControls.endsAt' => ({required Object time}) => 'Ends at ${time}',
			'videoControls.pipActive' => 'Playing in Picture-in-Picture',
			'videoControls.pipFailed' => 'Picture-in-picture failed to start',
			'videoControls.screenshotSaved' => 'Screenshot saved',
			'videoControls.zoomPercent' => ({required Object percent}) => 'Zoom ${percent}%',
			'videoControls.pipErrors.androidVersion' => 'Requires Android 8.0 or newer',
			'videoControls.pipErrors.iosVersion' => 'Requires iOS 15.0 or newer',
			'videoControls.pipErrors.permissionDisabled' => 'Picture-in-picture is disabled. Enable it in system settings.',
			'videoControls.pipErrors.notSupported' => 'Device doesn\'t support picture-in-picture mode',
			'videoControls.pipErrors.voSwitchFailed' => 'Failed to switch video output for picture-in-picture',
			'videoControls.pipErrors.failed' => 'Picture-in-picture failed to start',
			'videoControls.pipErrors.unknown' => 'An error occurred',
			'videoControls.chapters' => 'Chapters',
			'videoControls.noChaptersAvailable' => 'No chapters available',
			'videoControls.queue' => 'Queue',
			'videoControls.noQueueItems' => 'No items in queue',
			'videoControls.searchSubtitles' => 'Search Subtitles',
			'videoControls.language' => 'Language',
			'videoControls.noSubtitlesFound' => 'No subtitles found',
			'videoControls.downloadedSubtitle' => 'Downloaded',
			'videoControls.noSubtitlesAvailable' => 'No subtitles available',
			'videoControls.noAudioTracksAvailable' => 'No audio tracks available',
			'videoControls.noTracksAvailable' => 'No tracks available',
			'videoControls.subtitleDownloaded' => 'Subtitle downloaded',
			'videoControls.subtitleDownloadFailed' => 'Failed to download subtitle',
			'videoControls.searchLanguages' => 'Search languages...',
			'videoControls.airplayButton' => 'AirPlay',
			'videoControls.forcedTrackSuffix' => '(Forced)',
			'userStatus.admin' => 'Admin',
			'userStatus.restricted' => 'Restricted',
			'userStatus.protected' => 'Protected',
			'userStatus.current' => 'CURRENT',
			'messages.markedAsWatched' => 'Marked as watched',
			'messages.markedAsUnwatched' => 'Marked as unwatched',
			'messages.markedAsWatchedOffline' => 'Marked as watched (will sync when online)',
			'messages.markedAsUnwatchedOffline' => 'Marked as unwatched (will sync when online)',
			'messages.autoRemovedWatchedDownload' => ({required Object title}) => 'Auto-removed: ${title}',
			'messages.removedFromContinueWatching' => 'Removed from Continue Watching',
			'messages.hiddenFromContinueWatching' => 'Hidden from Continue Watching',
			'messages.errorLoading' => 'Error',
			'messages.fileInfoNotAvailable' => 'File information not available',
			'messages.errorLoadingFileInfo' => 'Error loading file info',
			'messages.errorLoadingSeries' => 'Error loading series',
			'messages.musicNotSupported' => 'Music playback is not yet supported',
			'messages.noDescriptionAvailable' => 'No description available',
			'messages.noProfilesAvailable' => 'No profiles available',
			'messages.contactAdminForProfiles' => 'Contact your server administrator to add profiles',
			'messages.unableToDetermineLibrarySection' => 'Unable to determine library section for this item',
			'messages.logsCleared' => 'Logs cleared',
			'messages.logsCopied' => 'Logs copied to clipboard',
			'messages.noLogsAvailable' => 'No logs available',
			'messages.libraryScanning' => ({required Object title}) => 'Scanning "${title}"...',
			'messages.libraryScanStarted' => ({required Object title}) => 'Library scan started for "${title}"',
			'messages.libraryScanFailed' => 'Failed to scan library',
			'messages.metadataRefreshing' => ({required Object title}) => 'Refreshing metadata for "${title}"...',
			'messages.metadataRefreshStarted' => ({required Object title}) => 'Metadata refresh started for "${title}"',
			'messages.metadataRefreshFailed' => 'Failed to refresh metadata',
			'messages.logoutConfirm' => 'Are you sure you want to logout?',
			'messages.noSeasonsFound' => 'No seasons found',
			'messages.seasonsLoadFailed' => 'Couldn\'t load seasons',
			'messages.noEpisodesFound' => 'No episodes found in first season',
			'messages.noEpisodesFoundGeneral' => 'No episodes found',
			'messages.episodesLoadFailed' => 'Couldn\'t load episodes',
			'messages.noResultsFound' => 'No results found',
			'messages.sleepTimerSet' => ({required Object label}) => 'Sleep timer set for ${label}',
			'messages.noItemsAvailable' => 'No items available',
			'messages.failedToCreatePlayQueueNoItems' => 'Failed to create play queue - no items',
			'messages.failedPlayback' => ({required Object action}) => 'Failed to ${action}',
			'messages.switchingToCompatiblePlayer' => 'Switching to compatible player...',
			'messages.serverLimitTitle' => 'Playback failed',
			'messages.serverLimitBody' => 'Server error (HTTP 500). A bandwidth/transcoding limit likely rejected this session. Ask the owner to adjust it.',
			'messages.deviceLimitBody' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'This server lets ${n} device watch at once with this account, and that number is reached. Stop or close the player on another device and try again.', other: 'This server lets ${n} devices watch at once with this account, and that number is reached. Stop or close the player on another device and try again.', ), 
			'messages.deviceLimitBodyUnknown' => 'This server already has as many devices watching with this account as it allows. Stop or close the player on another device and try again.',
			'messages.streamLostBody' => 'The server no longer gives this video to this device. Try again to continue where you were.',
			'messages.logsUploaded' => 'Logs uploaded',
			'messages.logsUploadFailed' => 'Failed to upload logs',
			'messages.logsUploadTooLarge' => 'The log is too large to upload. Clear it, reproduce the problem, and upload again.',
			'messages.logsUploadRateLimited' => ({required Object seconds}) => 'Uploaded too soon after the last one. Try again in ${seconds} seconds.',
			'messages.logsUploadRefused' => ({required Object status}) => 'The log server refused the upload (HTTP ${status}).',
			'messages.logsUploadServerError' => ({required Object status}) => 'The log server ran into a problem (HTTP ${status}). Try again later.',
			'messages.logsUploadNetworkError' => 'Could not reach the log server. Check your connection and try again.',
			'messages.logId' => 'Log ID',
			'messages.dvdNotSupported' => 'DVD discs aren\'t supported on this device.',
			'messages.discNotSupported' => 'This disc format isn\'t supported on this device.',
			'subtitlingStyling.text' => 'Text',
			'subtitlingStyling.border' => 'Border',
			'subtitlingStyling.background' => 'Background',
			'subtitlingStyling.fontSize' => 'Font Size',
			'subtitlingStyling.textColor' => 'Text Color',
			'subtitlingStyling.borderSize' => 'Border Size',
			'subtitlingStyling.borderColor' => 'Border Color',
			'subtitlingStyling.backgroundOpacity' => 'Background Opacity',
			'subtitlingStyling.backgroundColor' => 'Background Color',
			'subtitlingStyling.position' => 'Position',
			'subtitlingStyling.assOverride' => 'ASS Override',
			'subtitlingStyling.bold' => 'Bold',
			'subtitlingStyling.italic' => 'Italic',
			'subtitlingStyling.renderResolution' => 'Render Resolution',
			'subtitlingStyling.renderResolutionScreen' => 'Screen resolution',
			'subtitlingStyling.renderResolutionVideo' => 'Video resolution',
			'mpvConfig.title' => 'mpv.conf',
			'mpvConfig.description' => 'Advanced video player settings',
			'mpvConfig.presets' => 'Presets',
			'mpvConfig.noPresets' => 'No saved presets',
			'mpvConfig.saveAsPreset' => 'Save as Preset...',
			'mpvConfig.presetName' => 'Preset Name',
			'mpvConfig.presetNameHint' => 'Enter a name for this preset',
			'mpvConfig.loadPreset' => 'Load',
			'mpvConfig.deletePreset' => 'Delete',
			'mpvConfig.presetSaved' => 'Preset saved',
			'mpvConfig.presetLoaded' => 'Preset loaded',
			'mpvConfig.presetDeleted' => 'Preset deleted',
			'mpvConfig.confirmDeletePreset' => 'Are you sure you want to delete this preset?',
			'mpvConfig.configPlaceholder' => 'gpu-api=vulkan\nhwdec=auto\n# comment',
			'dialog.confirmAction' => 'Confirm Action',
			'profiles.addPleyaProfile' => 'Add Pleya profile',
			'profiles.switchingProfile' => 'Switching profile…',
			'profiles.deleteThisProfileTitle' => 'Delete this profile?',
			'profiles.deleteThisProfileMessage' => ({required Object displayName}) => 'Remove ${displayName}. Connections aren\'t affected.',
			'profiles.active' => 'Active',
			'profiles.manage' => 'Manage',
			'profiles.delete' => 'Delete',
			'profiles.signOut' => 'Sign out',
			'profiles.signOutPlexTitle' => 'Sign out of Plex?',
			'profiles.signOutPlexMessage' => ({required Object displayName}) => 'Remove ${displayName} and all Plex Home users? Sign back in anytime. Downloads from this account stay on this device and keep taking up space.',
			'profiles.signedOutPlex' => 'Signed out of Plex.',
			'profiles.signOutFailed' => 'Sign out failed.',
			'profiles.sectionTitle' => 'Profiles',
			'profiles.summarySingle' => 'Add profiles to mix managed users and local identities',
			'profiles.summaryMultiple' => ({required Object count}) => '${count} profiles',
			'profiles.removeConnectionTitle' => 'Remove connection?',
			'profiles.removeConnectionMessage' => ({required Object displayName, required Object connectionLabel}) => 'Remove ${displayName}\'s access to ${connectionLabel}. Other profiles keep it.',
			'profiles.deleteProfileTitle' => 'Delete profile?',
			'profiles.deleteProfileMessage' => ({required Object displayName}) => 'Remove ${displayName} and its connections. Servers stay available.',
			'profiles.profileNameLabel' => 'Profile name',
			'profiles.pinProtectionLabel' => 'PIN protection',
			'profiles.pinManagedByPlex' => 'PIN managed by Plex. Edit on plex.tv.',
			'profiles.noPinSetEditOnPlex' => 'No PIN set. To require one, edit the home user on plex.tv.',
			'profiles.setPin' => 'Set PIN',
			'profiles.setPinTitle' => 'Set PIN',
			'profiles.confirmPinTitle' => 'Confirm PIN',
			'profiles.pinSet' => 'PIN set',
			'profiles.changePin' => 'Change',
			'profiles.removePin' => 'Remove',
			'profiles.connectionsLabel' => 'Connections',
			'profiles.add' => 'Add',
			'profiles.deleteProfileButton' => 'Delete profile',
			'profiles.noConnectionsHint' => 'No connections — add one to use this profile.',
			'profiles.noConnections' => 'No connections',
			'profiles.plexHomeAccount' => 'Plex Home account',
			'profiles.connectionDefault' => 'Default',
			'profiles.connectionAs' => ({required Object displayName}) => 'as ${displayName}',
			'profiles.makeDefault' => 'Make default',
			'profiles.removeConnection' => 'Remove',
			'profiles.profileRenamed' => 'Profile renamed.',
			'profiles.borrowAddTo' => ({required Object displayName}) => 'Add to ${displayName}',
			'profiles.borrowExplain' => 'Borrow another profile\'s connection. PIN-protected profiles require a PIN.',
			'profiles.borrowEmpty' => 'Nothing to borrow yet.',
			'profiles.borrowEmptySubtitle' => 'Connect Plex or Jellyfin to another profile first.',
			'profiles.borrowFromProfile' => ({required Object displayName}) => 'From ${displayName}',
			'profiles.borrowConnectionBorrowed' => 'Connection borrowed.',
			'profiles.borrowFailed' => 'Failed to borrow connection.',
			'profiles.incorrectPin' => 'Incorrect PIN.',
			'profiles.plexPinNeedsInternet' => 'This PIN can only be checked with an internet connection. Try again when you\'re online.',
			'profiles.plexSignInExpiredTitle' => 'Plex sign-in expired',
			'profiles.plexSignInExpiredMessage' => ({required Object account}) => 'Plex no longer accepts the sign-in of ${account}. Sign in again to that account, then choose your profile.',
			'profiles.plexSignInAgainAs' => ({required Object account}) => 'Sign in to ${account}.',
			'profiles.plexSignInOtherAccount' => ({required Object account}) => 'Sign in with the account that is already connected here: ${account}. Nothing was changed.',
			'profiles.tooManyPinAttempts' => ({required Object seconds}) => 'Too many attempts. Try again in ${seconds} seconds.',
			'profiles.incorrectPinTryAgain' => 'Incorrect PIN. Please try again.',
			'profiles.sourceProfileMissingParentAccount' => 'Source profile is missing its parent account.',
			'profiles.failedToVerifyPin' => 'Failed to verify PIN.',
			'profiles.newProfile' => 'New profile',
			'profiles.profileNameHint' => 'e.g. Guests, Kids, Family Room',
			'profiles.pinProtectionOptional' => 'PIN protection (optional)',
			'profiles.pinExplain' => '4-digit PIN required to switch profiles.',
			'profiles.continueButton' => 'Continue',
			'profiles.pinsDontMatch' => 'PINs don\'t match',
			'profiles.initializeServicesFailed' => 'Failed to initialize profile services',
			'connections.sectionTitle' => 'Connections',
			'connections.addConnection' => 'Add connection',
			'connections.addConnectionSubtitleNoProfile' => 'Sign in with Plex or connect a Jellyfin server',
			'connections.addConnectionSubtitleScoped' => ({required Object displayName}) => 'Add to ${displayName}: Plex, Jellyfin, or another profile connection',
			'connections.sessionExpiredOne' => ({required Object name}) => 'Session expired for ${name}',
			'connections.sessionExpiredMany' => ({required Object count}) => 'Session expired for ${count} servers',
			'connections.signInAgain' => 'Sign in again',
			'connections.editJellyfinTitle' => 'Edit Jellyfin connection',
			'connections.editEmbyTitle' => 'Edit Emby connection',
			'connections.editJellyfinIntro' => ({required Object serverName}) => 'Add or remove URLs for ${serverName}. Pleya will use the reachable URL with the lowest latency.',
			'connections.localSources' => 'Sources on this device',
			'connections.removeSource' => 'Remove source',
			'connections.removeSourceConfirm' => ({required Object name}) => 'Remove "${name}" from this device? Downloaded items are kept.',
			'connections.pleyaServers' => 'Pleya Servers',
			'connections.disconnectServer' => 'Disconnect',
			'connections.disconnectServerConfirm' => ({required Object name}) => 'Disconnect from "${name}"? The sign-in for this server is removed from this device. Downloaded items are kept.',
			'connections.reauthRequired' => 'Sign-in required',
			'discover.discussions' => 'Discussions',
			'discover.seasonBadge' => ({required Object number}) => 'S${number}',
			'discover.commentLikes' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '${n} like', other: '${n} likes', ), 
			'discover.moreActions' => 'More actions',
			'discover.audioStream' => 'Audio stream',
			'discover.subtitlesRow' => 'Subtitles',
			'discover.manageTitle' => 'Manage',
			'discover.title' => 'Discover',
			'discover.forYou' => 'For you',
			'discover.switchProfile' => 'Switch Profile',
			'discover.noContentAvailable' => 'No content available',
			'discover.addMediaToLibraries' => 'Add some media to your libraries',
			'discover.continueWatching' => 'Continue Watching',
			'discover.continueWatchingIn' => ({required Object library}) => 'Continue Watching in ${library}',
			'discover.nextUp' => 'Next Up',
			'discover.nextUpIn' => ({required Object library}) => 'Next Up in ${library}',
			'discover.recentlyAdded' => 'Recently Added',
			'discover.recentlyReleased' => 'Recently Released',
			'discover.recentlyAddedIn' => ({required Object library}) => 'Recently Added in ${library}',
			'discover.playEpisode' => ({required Object season, required Object episode}) => 'S${season}E${episode}',
			'discover.overview' => 'Overview',
			'discover.readMore' => 'Read more',
			'discover.readMoreSemantic' => 'Read the full overview',
			'discover.cast' => 'Cast',
			'discover.episodeCountWatched' => ({required Object count, required Object watched}) => '${count} episodes · ${watched} watched',
			'discover.extras' => 'Trailers & Extras',
			'discover.studio' => 'Studio',
			'discover.rating' => 'Rating',
			'discover.movie' => 'Movie',
			'discover.watched' => 'Watched',
			'discover.tvShow' => 'TV Show',
			'discover.minutesLeft' => ({required Object minutes}) => '${minutes} min left',
			'discover.nextEpisodeStatus' => 'Next episode',
			'discover.newEpisodeStatus' => 'New episode',
			'discover.newSeasonStatus' => 'New season',
			'discover.cwSectionResumeShows' => 'Resume series',
			'discover.cwSectionResumeMovies' => 'Resume films',
			'discover.cwSectionNextEpisodes' => 'Next episodes',
			'discover.cwSectionStale' => 'Started earlier',
			'discover.hiddenItems' => 'Hidden items',
			'discover.restoreHidden' => 'Restore',
			'discover.hiddenItemsHint' => 'Hidden on this device only. Restore puts a title back in Continue Watching.',
			'discover.watchedAgo.today' => 'today',
			'discover.watchedAgo.yesterday' => 'yesterday',
			'discover.watchedAgo.days' => ({required Object count}) => '${count} days ago',
			'discover.watchedAgo.weeks' => ({required Object count}) => '${count} weeks ago',
			'discover.watchedAgo.months' => ({required Object count}) => '${count} months ago',
			'discover.moreLikeThis' => 'More Like This',
			'discover.becauseYouWatched' => ({required Object title}) => 'Because you watched ${title}',
			'discover.becauseYouAreWatching' => ({required Object title}) => 'Because you\'re watching ${title}',
			'discover.latestShows' => 'Recently Added Shows',
			'discover.topRated' => 'Top Rated',
			'discover.somethingDifferent' => 'Something Different',
			'discover.topPicksForYou' => 'Top Picks for You',
			'discover.becauseYouLike' => ({required Object genre}) => 'Because you like ${genre}',
			'discover.moreWithActor' => ({required Object name}) => 'More with ${name}',
			'discover.moreFromDirector' => ({required Object name}) => 'More from ${name}',
			'discover.hiddenGems' => 'Hidden Gems',
			'discover.watchedBy' => ({required Object names}) => 'Watched by ${names}',
			'discover.watchedByYou' => 'You',
			'discover.watchedByAnd' => 'and',
			'discover.watchedByOthers' => ({required Object count}) => '${count} others',
			'discover.statsPlays' => ({required Object count}) => 'Played ${count} times',
			'discover.statsViewers' => ({required Object count}) => 'by ${count} people',
			'discover.statsWatchTime' => ({required Object duration}) => '${duration} watched',
			'discover.statsRecent' => ({required Object count}) => '${count} in the last 30 days',
			'discover.watchingSeriesBy' => ({required Object names}) => 'Watching this show: ${names}',
			'discover.activityBy' => ({required Object names}) => 'Activity by ${names}',
			'discover.activityByYou' => 'you',
			'discover.activityPlays' => ({required Object count}) => 'Played ${count}×',
			'discover.activityViewers' => ({required Object count}) => '${count} viewers',
			'discover.activityOwnProgress' => ({required Object season, required Object episode}) => 'You\'re at S${season} E${episode}',
			'discover.techSubtitles' => 'Subtitles',
			'discover.techEpisode' => ({required Object season, required Object episode}) => 'Next episode · S${season} E${episode}',
			'discover.seasonsHeading' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 season', other: '${n} seasons', ), 
			'discover.seasonEpisodes' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 episode', other: '${n} episodes', ), 
			'discover.seasonEpisodesLeft' => ({required Object count}) => '${count} left to watch',
			'discover.trackScopeMovie' => ({required Object title}) => '${title} · applies to this film',
			'discover.trackScopeSeries' => ({required Object title}) => '${title} · for this series',
			'discover.trackChoiceNote' => 'Your choice is remembered and used when you press Resume or Play.',
			'discover.trackChoiceNoteOnce' => 'Not remembered. Applies when you play from this page; your profile language comes first.',
			'discover.scoreRtCritics' => 'Rotten Tomatoes critics',
			'discover.scoreRtAudience' => 'Rotten Tomatoes audience',
			'discover.scoreCommunity' => 'Community score',
			'discover.castAndCrew' => 'Cast & Crew',
			'discover.ratingsAndReviews' => 'Ratings & Reviews',
			'discover.seriesTab' => 'Series',
			'discover.episodeBadge' => ({required Object number}) => 'E${number}',
			'discover.directedBy' => ({required Object names}) => 'Directed by ${names}',
			'discover.trailer' => 'Trailer',
			'discover.extra' => 'Extra',
			'discover.reviews' => 'Reviews',
			'discover.reviewOpenSource' => 'Read at source',
			'mobileDetail.similarTab' => 'Similar',
			'mobileDetail.extrasTab' => 'Extras',
			'errors.searchFailed' => 'Search failed',
			'errors.connectionTimeout' => ({required Object context}) => 'Connection timeout while loading ${context}',
			'errors.connectionFailed' => 'Unable to connect to media server',
			'errors.failedToLoad' => ({required Object context}) => 'Failed to load ${context}',
			'errors.noClientAvailable' => 'No client available',
			'errors.authenticationFailed' => 'Authentication failed',
			'errors.couldNotLaunchUrl' => 'Could not launch auth URL',
			'errors.pleaseEnterToken' => 'Please enter a token',
			'errors.invalidToken' => 'Invalid token',
			'errors.failedToVerifyToken' => 'Failed to verify token',
			'errors.failedToSwitchProfile' => ({required Object displayName}) => 'Failed to switch to ${displayName}',
			'errors.failedToDeleteProfile' => ({required Object displayName}) => 'Failed to delete ${displayName}',
			'errors.failedToRate' => 'Couldn\'t update rating',
			'errors.somethingWentWrongTryAgain' => 'Something went wrong. Try again.',
			'errors.couldNotLoad' => ({required Object context}) => 'Couldn\'t load ${context}. Try again.',
			'notices.serverSilentTitle' => 'The server hasn\'t responded yet',
			'notices.serverSilentWaitingTitle' => 'Waiting for the server',
			'notices.serverSilentFromStartBody' => 'The server you chose is still silent. If you choose Play now, Pleya may use another server.',
			'notices.serverSilentBody' => 'Pleya doesn\'t know yet where you left off. If you choose Play now, you may lose newer progress from another device.',
			'notices.serverSilentKeepWaiting' => 'Keep waiting',
			'notices.serverSilentPlayNow' => 'Play now',
			'notices.connectionTimeoutTitle' => 'Connection timed out',
			'notices.connectionTimeoutBody' => ({required Object context}) => '${context} took too long to respond',
			'notices.connectionFailedTitle' => 'Can\'t connect',
			'notices.connectionFailedBody' => ({required Object serverName}) => '${serverName} isn\'t responding',
			'notices.couldNotLoadTitle' => ({required Object context}) => 'Couldn\'t load ${context}',
			'notices.genericErrorTitle' => 'Something went wrong',
			'notices.authFailedTitle' => 'Sign-in failed',
			'notices.playbackStartingTitle' => 'Starting playback',
			'notices.playbackStoppedTitle' => 'Playback stopped',
			'notices.playbackFileUnavailableTitle' => 'File not available',
			'notices.playbackFileUnavailableBody' => 'The server can\'t reach the video file. Check that the drive or folder it\'s on is still connected.',
			'notices.playbackSegmentUnavailableBody' => 'This part of the video isn\'t available right now',
			'notices.playbackConnectionLostBody' => 'Lost connection to the server',
			'notices.playbackCodecUnsupportedBody' => 'This file\'s format isn\'t supported on this device',
			'notices.playbackServerErrorBody' => 'The server hit an error while transcoding',
			'libraries.cinemaReorderHint' => 'Select: pick up/drop · ↑↓: move · Menu: done',
			'libraries.cinemaVisible' => 'Visible',
			'libraries.cinemaHidden' => 'Hidden in this profile',
			'libraries.cinemaOptionsHint' => 'Select for library options',
			'libraries.cinemaSummaryTitle' => 'One library.',
			'libraries.cinemaSummaryHint' => 'All options with Select.',
			'libraries.alphabetScrubber' => 'Browse alphabetically',
			'libraries.title' => 'Libraries',
			'libraries.fallbackTitle' => 'Library',
			'libraries.itemCount' => ({required Object count}) => '${count} items',
			'libraries.oneItem' => '1 item',
			'libraries.scanLibraryFiles' => 'Scan Library Files',
			'libraries.scanLibrary' => 'Scan Library',
			'libraries.analyze' => 'Analyze',
			'libraries.analyzeLibrary' => 'Analyze Library',
			'libraries.refreshMetadata' => 'Refresh Metadata',
			'libraries.emptyTrash' => 'Empty Trash',
			'libraries.emptyingTrash' => ({required Object title}) => 'Emptying trash for "${title}"...',
			'libraries.trashEmptied' => ({required Object title}) => 'Trash emptied for "${title}"',
			'libraries.failedToEmptyTrash' => 'Failed to empty trash',
			'libraries.analyzing' => ({required Object title}) => 'Analyzing "${title}"...',
			'libraries.analysisStarted' => ({required Object title}) => 'Analysis started for "${title}"',
			'libraries.failedToAnalyze' => 'Failed to analyze library',
			'libraries.failedToRefreshMetadata' => 'Failed to refresh metadata',
			'libraries.failedToScan' => 'Failed to scan library',
			'libraries.noLibrariesFound' => 'No libraries found',
			'libraries.allLibrariesHidden' => 'All libraries are hidden',
			'libraries.hiddenLibrariesCount' => ({required Object count}) => 'Hidden libraries (${count})',
			'libraries.thisLibraryIsEmpty' => 'This library is empty',
			'libraries.all' => 'All',
			'libraries.clearAll' => 'Clear All',
			'libraries.scanLibraryConfirm' => ({required Object title}) => 'Are you sure you want to scan "${title}"?',
			'libraries.nextScheduledScan' => ({required Object time}) => 'Next scheduled scan: ${time}.',
			'libraries.analyzeLibraryConfirm' => ({required Object title}) => 'Are you sure you want to analyze "${title}"?',
			'libraries.refreshMetadataConfirm' => ({required Object title}) => 'Are you sure you want to refresh metadata for "${title}"?',
			'libraries.emptyTrashConfirm' => ({required Object title}) => 'Are you sure you want to empty trash for "${title}"?',
			'libraries.manageLibraries' => 'Manage Libraries',
			'libraries.sort' => 'Sort',
			'libraries.sortBy' => 'Sort By',
			'libraries.filterBy' => 'Filter By',
			'libraries.filters' => 'Filters',
			'libraries.confirmActionMessage' => 'Are you sure you want to perform this action?',
			'libraries.showLibrary' => 'Show library',
			'libraries.hideLibrary' => 'Hide library',
			'libraries.libraryOptions' => 'Library options',
			_ => null,
		} ?? switch (path) {
			'libraries.content' => 'library content',
			'libraries.selectLibrary' => 'Select library',
			'libraries.openInAllMovies' => 'Open in All Movies',
			'libraries.openInAllSeries' => 'Open in All Series',
			'libraries.openInCatalogSubtitle' => 'with this source as filter',
			'libraries.refreshAllLibraries' => 'Refresh All',
			'libraries.reorder' => 'Reorder',
			'libraries.reorderIntro' => 'Use the arrows to change the order. It applies to the source picker and to Home.',
			'libraries.filtersWithCount' => ({required Object count}) => 'Filters (${count})',
			'libraries.noRecommendations' => 'No recommendations available',
			'libraries.noCollections' => 'No collections in this library',
			'libraries.noFoldersFound' => 'No folders found',
			'libraries.folders' => 'folders',
			'libraries.tabs.recommended' => 'Recommended',
			'libraries.tabs.browse' => 'Browse',
			'libraries.tabs.collections' => 'Collections',
			'libraries.tabs.playlists' => 'Playlists',
			'libraries.groupings.title' => 'Grouping',
			'libraries.groupings.all' => 'All',
			'libraries.groupings.movies' => 'Movies',
			'libraries.groupings.shows' => 'TV Shows',
			'libraries.groupings.seasons' => 'Seasons',
			'libraries.groupings.episodes' => 'Episodes',
			'libraries.groupings.folders' => 'Folders',
			'libraries.filterCategories.genre' => 'Genre',
			'libraries.filterCategories.audioLanguage' => 'Audio language',
			'libraries.filterCategories.year' => 'Year',
			'libraries.filterCategories.contentRating' => 'Content Rating',
			'libraries.filterCategories.tag' => 'Tag',
			'libraries.filterCategories.unwatched' => 'Unwatched',
			'libraries.filterCategories.resolution' => 'Resolution',
			'libraries.sortLabels.title' => 'Title',
			'libraries.sortLabels.dateAdded' => 'Date Added',
			'libraries.sortLabels.releaseDate' => 'Release Date',
			'libraries.sortLabels.rating' => 'Rating',
			'libraries.sortLabels.communityRating' => 'Community Rating',
			'libraries.sortLabels.criticRating' => 'Critic Rating',
			'libraries.sortLabels.userRating' => 'User Rating',
			'libraries.sortLabels.lastPlayed' => 'Last Played',
			'libraries.sortLabels.datePlayed' => 'Date Played',
			'libraries.sortLabels.playCount' => 'Play Count',
			'libraries.sortLabels.productionYear' => 'Production Year',
			'libraries.sortLabels.runtime' => 'Runtime',
			'libraries.sortLabels.officialRating' => 'Official Rating',
			'libraries.sortLabels.premiereDate' => 'Premiere Date',
			'libraries.sortLabels.startDate' => 'Start Date',
			'libraries.sortLabels.airTime' => 'Air Time',
			'libraries.sortLabels.studio' => 'Studio',
			'libraries.sortLabels.random' => 'Random',
			'libraries.sortLabels.dateShared' => 'Date Shared',
			'libraries.sortLabels.latestEpisodeAirDate' => 'Latest Episode Air Date',
			'libraries.sortLabels.lastEpisodeDateAdded' => 'Last Episode Date Added',
			'about.title' => 'About',
			'about.openSourceLicenses' => 'Open Source Licenses',
			'about.versionLabel' => ({required Object version}) => 'Version ${version}',
			'about.appDescription' => 'A beautiful Plex and Jellyfin client for Flutter',
			'about.viewLicensesDescription' => 'View licenses of third-party libraries',
			'about.sourceCode' => 'Source code',
			'about.sourceCodeDescription' => 'Corresponding source for this build (GPL-3.0)',
			'about.basedOnPlezy' => 'Based on Plezy',
			'about.upstreamProject' => 'Upstream project',
			'about.privacyPolicy' => 'Privacy policy',
			'about.licence' => 'Licence',
			'about.sources' => 'Sources',
			'about.tmdbSource' => 'TMDB: age rating, genres, cast, score, streaming services, trending and similar titles for Big P, and descriptions, genres, age ratings and artwork for titles on a Pleya Server.',
			'about.tmdbAttribution' => 'This product uses the TMDB API but is not endorsed or certified by TMDB.',
			'about.wikidataSource' => 'Wikidata (CC0): age rating (MPA) of films for Big P.',
			'about.tvmazeSource' => 'TVmaze (CC BY-SA): genres, runtime and score of series for Big P.',
			'about.traktSource' => 'Trakt: age rating, genres, runtime and score for Big P.',
			'serverSelection.allServerConnectionsFailed' => 'Couldn\'t connect to any servers. Check your network.',
			'serverSelection.noServersFoundForAccount' => ({required Object username, required Object email}) => 'No servers found for ${username} (${email})',
			'serverSelection.noServersFoundTitle' => 'No media servers found',
			'serverSelection.noServersFoundDescription' => 'Your Plex account doesn\'t have access to any servers yet. Ask the server owner to share their library with you, or connect a Jellyfin server instead.',
			'serverSelection.noServersFoundTryJellyfin' => 'Connect a Jellyfin server',
			'serverSelection.noServersFoundRetryPlex' => 'Try a different Plex account',
			'serverSelection.failedToLoadServers' => 'Failed to load servers',
			'serverSelection.failedToLoadServersDescription' => 'Something went wrong while loading your servers. Check your internet connection and try again.',
			'serverSelection.networkErrorTitle' => 'Can\'t reach the server',
			'serverSelection.networkErrorDescription' => 'Pleya couldn\'t connect to the internet. Check your network and try again.',
			'hubDetail.title' => 'Title',
			'hubDetail.releaseYear' => 'Release Year',
			'hubDetail.dateAdded' => 'Date Added',
			'hubDetail.rating' => 'Rating',
			'hubDetail.noItemsFound' => 'No items found',
			'logs.clearLogs' => 'Clear Logs',
			'logs.copyLogs' => 'Copy Logs',
			'logs.uploadLogs' => 'Upload Logs',
			'logs.refreshLogs' => 'Refresh',
			'logs.levelFilter' => 'Level',
			'logs.levelAll' => 'All',
			'logs.levelWarnings' => 'Warnings',
			'logs.levelErrors' => 'Errors',
			'logs.noMatchingLogs' => 'No lines at this level',
			'logs.lineCount' => ({required Object shown, required Object total}) => '${shown} of ${total} lines',
			'licenses.relatedPackages' => 'Related Packages',
			'licenses.license' => 'License',
			'licenses.licenseNumber' => ({required Object number}) => 'License ${number}',
			'licenses.licensesCount' => ({required Object count}) => '${count} licenses',
			'navigation.libraries' => 'Libraries',
			'navigation.downloads' => 'Downloads',
			'navigation.liveTv' => 'Live TV',
			'navigation.watchlist' => 'Watchlist',
			'navigation.myPleya' => 'My Pleya',
			'watchlist.title' => 'Watchlist',
			'watchlist.seeAll' => 'See all',
			'watchlist.empty' => 'Nothing on your watchlist yet',
			'watchlist.emptyBody' => 'Titles you add from Plex or mark as a Jellyfin favorite show up here.',
			'watchlist.emptyFiltered' => 'No titles match this filter',
			'watchlist.retry' => 'Try again',
			'watchlist.notAvailable' => 'Not available',
			'watchlist.checking' => 'Checking',
			'watchlist.notFoundOnServers' => 'Not found on your connected media servers',
			'watchlist.coverageIncomplete' => 'Some of your media servers could not be reached. This title may already be there.',
			'watchlist.remove' => 'Remove from Watchlist',
			'watchlist.add' => 'Add to Watchlist',
			'watchlist.added' => 'Added to Watchlist',
			'watchlist.removed' => 'Removed from Watchlist',
			'watchlist.addFailed' => 'Could not update your watchlist',
			'watchlist.partiallyFailed' => 'Removed from some lists only. Your watchlist has been refreshed.',
			'watchlist.offlineRejected' => 'You need a connection to change your watchlist',
			'watchlist.filterAll' => 'All',
			'watchlist.filterMovies' => 'Movies',
			'watchlist.filterShows' => 'Shows',
			'watchlist.filterAvailable' => 'Available',
			'watchlist.sortRecentlyAdded' => 'Recently added',
			'watchlist.sortTitle' => 'Title',
			'watchlist.sortYear' => 'Year',
			'watchlist.emptyFilteredBody' => ({required Object count}) => 'Your watchlist has ${count} titles, but none of them match this filter.',
			'watchlist.coverageIncompleteList' => 'One of your servers could not be reached, so this list may be incomplete.',
			'watchlist.rail.kind' => 'Type',
			'watchlist.rail.availability' => 'Availability',
			'myPleya.title' => 'My Pleya',
			'myPleya.downloadsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 download', other: '{n} downloads', ), 
			'myPleya.seeAll' => 'See all',
			'myPleya.librariesSubtitle' => 'Movies, shows and sources',
			'myPleya.downloadsSubtitle' => 'Available offline',
			'myPleya.requestsSubtitle' => 'Your requests and their status',
			'myPleya.bigPSubtitle' => 'Ask, discover and find things faster.',
			'myPleya.serversOnline' => ({required Object count}) => '${count} online',
			'myPleya.activitySubtitle' => 'Who is watching now?',
			'myPleya.watchTogether' => 'Watch together',
			'myPleya.watchTogetherSubtitle' => 'Play in sync',
			'myPleya.settingsSubtitle' => 'Everything the way you like it',
			'myPleya.aboutSubtitle' => 'Version and information',
			'myPleya.logsSubtitle' => 'Diagnostics and help',
			'myPleya.librariesCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 library', other: '${n} libraries', ), 
			'myPleya.collectionsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 collection', other: '${n} collections', ), 
			'myPleya.playlistsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 list', other: '${n} lists', ), 
			'liveTv.serverNotAvailable' => 'Live TV server is not available.',
			'liveTv.serverNotConnected' => 'Live TV server is not connected.',
			'liveTv.title' => 'Live TV',
			'liveTv.guide' => 'Guide',
			'liveTv.noChannels' => 'No channels available',
			'liveTv.noDvr' => 'No DVR configured on any server',
			'liveTv.noPrograms' => 'No program data available',
			'liveTv.liveStreamFailed' => 'Live stream failed',
			'liveTv.unknownProgram' => 'Unknown Program',
			'liveTv.unknownHub' => 'Unknown',
			'liveTv.unknownError' => 'Unknown error',
			'liveTv.channelNumber' => ({required Object number}) => 'Channel ${number}',
			'liveTv.unknownChannel' => 'Unknown channel',
			'liveTv.live' => 'LIVE',
			'liveTv.reloadGuide' => 'Reload Guide',
			'liveTv.now' => 'Now',
			'liveTv.today' => 'Today',
			'liveTv.tomorrow' => 'Tomorrow',
			'liveTv.startsInMinutes' => ({required Object minutes}) => 'Starts in ${minutes} min',
			'liveTv.dayAtTime' => ({required Object day, required Object time}) => '${day} at ${time}',
			'liveTv.midnight' => 'Midnight',
			'liveTv.overnight' => 'Overnight',
			'liveTv.morning' => 'Morning',
			'liveTv.daytime' => 'Daytime',
			'liveTv.evening' => 'Evening',
			'liveTv.lateNight' => 'Late Night',
			'liveTv.whatsOn' => 'What\'s On',
			'liveTv.watchChannel' => 'Watch Channel',
			'liveTv.favorites' => 'Favorites',
			'liveTv.reorderFavorites' => 'Reorder Favorites',
			'liveTv.favoritesSaveFailed' => 'Could not save your favorite channels',
			'liveTv.joinSession' => 'Join Session in Progress',
			'liveTv.watchFromStart' => ({required Object minutes}) => 'Watch from start (${minutes} min ago)',
			'liveTv.watchLive' => 'Watch Live',
			'liveTv.goToLive' => 'Go to Live',
			'liveTv.record' => 'Record',
			'liveTv.recordEpisode' => 'Record Episode',
			'liveTv.recordSeries' => 'Record Series',
			'liveTv.recordOptions' => 'Record Options',
			'liveTv.recordings' => 'Recordings',
			'liveTv.scheduledRecordings' => 'Scheduled',
			'liveTv.recordingRules' => 'Recording Rules',
			'liveTv.noScheduledRecordings' => 'Nothing scheduled to record',
			'liveTv.noRecordingRules' => 'No recording rules yet',
			'liveTv.manageRecording' => 'Manage recording',
			'liveTv.cancelRecording' => 'Cancel recording',
			'liveTv.cancelRecordingTitle' => 'Cancel this recording?',
			'liveTv.cancelRecordingMessage' => ({required Object title}) => '${title} will no longer be recorded.',
			'liveTv.channelCount' => ({required Object count}) => '${count} channels',
			'liveTv.deleteRule' => 'Delete rule',
			'liveTv.oneChannel' => 'one channel',
			'liveTv.deleteRuleTitle' => 'Delete recording rule?',
			'liveTv.deleteRuleMessage' => ({required Object title}) => 'Future episodes of ${title} will not be recorded.',
			'liveTv.recordingScheduled' => 'Recording scheduled',
			'liveTv.alreadyScheduled' => 'This program is already scheduled',
			'liveTv.dvrAdminRequired' => 'DVR settings require an admin account',
			'liveTv.recordingsReadOnly' => 'This is a borrowed connection: recordings can be viewed, not changed.',
			'liveTv.recordingFailed' => 'Couldn\'t schedule recording',
			'liveTv.recordingTargetMissing' => 'Couldn\'t determine recording library',
			'liveTv.recordNotAvailable' => 'Recording not available for this program',
			'liveTv.recordingCancelled' => 'Recording cancelled',
			'liveTv.recordingRuleDeleted' => 'Recording rule deleted',
			'liveTv.processRecordingRules' => 'Re-evaluate rules',
			'liveTv.loadingRecordings' => 'Loading recordings...',
			'liveTv.recordingInProgress' => 'Recording now',
			'liveTv.recordingsCount' => ({required Object count}) => '${count} scheduled',
			'liveTv.editRule' => 'Edit rule',
			'liveTv.editRuleAction' => 'Edit',
			'liveTv.recordingRuleUpdated' => 'Recording rule updated',
			'liveTv.guideReloadRequested' => 'Guide refresh requested',
			'liveTv.rulesProcessRequested' => 'Rule re-evaluation requested',
			'liveTv.recordShow' => 'Record show',
			'collections.title' => 'Collections',
			'collections.collection' => 'Collection',
			'collections.empty' => 'Collection is empty',
			'collections.emptyBody' => 'Add titles to this collection to see them here.',
			'collections.inThisCollection' => 'In this collection',
			'collections.unknownLibrarySection' => 'Cannot delete: Unknown library section',
			'collections.deleteCollection' => 'Delete Collection',
			'collections.deleteConfirm' => ({required Object title}) => 'Delete "${title}"? This can\'t be undone.',
			'collections.deleted' => 'Collection deleted',
			'collections.deleteFailed' => 'Failed to delete collection',
			'collections.deleteFailedWithError' => 'Failed to delete collection',
			'collections.failedToLoadItems' => 'Failed to load collection items',
			'collections.selectCollection' => 'Select Collection',
			'collections.collectionName' => 'Collection Name',
			'collections.enterCollectionName' => 'Enter collection name',
			'collections.addedToCollection' => 'Added to collection',
			'collections.errorAddingToCollection' => 'Failed to add to collection',
			'collections.created' => 'Collection created',
			'collections.removeFromCollection' => 'Remove from collection',
			'collections.removeFromCollectionConfirm' => ({required Object title}) => 'Remove "${title}" from this collection?',
			'collections.removedFromCollection' => 'Removed from collection',
			'collections.removeFromCollectionFailed' => 'Failed to remove from collection',
			'collections.removeFromCollectionError' => 'Error removing from collection',
			'collections.searchCollections' => 'Search collections...',
			'playlists.title' => 'Playlists',
			'playlists.playlist' => 'Playlist',
			'playlists.noPlaylists' => 'No playlists found',
			'playlists.create' => 'Create Playlist',
			'playlists.playlistName' => 'Playlist Name',
			'playlists.enterPlaylistName' => 'Enter playlist name',
			'playlists.delete' => 'Delete Playlist',
			'playlists.removeItem' => 'Remove from Playlist',
			'playlists.smartPlaylist' => 'Smart Playlist',
			'playlists.itemCount' => ({required Object count}) => '${count} items',
			'playlists.oneItem' => '1 item',
			'playlists.emptyPlaylist' => 'This playlist is empty',
			'playlists.deleteConfirm' => 'Delete Playlist?',
			'playlists.deleteMessage' => ({required Object name}) => 'Are you sure you want to delete "${name}"?',
			'playlists.created' => 'Playlist created',
			'playlists.deleted' => 'Playlist deleted',
			'playlists.itemAdded' => 'Added to playlist',
			'playlists.itemRemoved' => 'Removed from playlist',
			'playlists.selectPlaylist' => 'Select Playlist',
			'playlists.errorCreating' => 'Failed to create playlist',
			'playlists.errorDeleting' => 'Failed to delete playlist',
			'playlists.errorLoading' => 'Failed to load playlists',
			'playlists.errorAdding' => 'Failed to add to playlist',
			'playlists.errorReordering' => 'Failed to reorder playlist item',
			'playlists.changedElsewhere' => 'This playlist changed elsewhere. It has been reloaded, so make your move again.',
			'playlists.errorRemoving' => 'Failed to remove from playlist',
			'watchTogether.title' => 'Watch Together',
			'watchTogether.description' => 'Watch content in sync with friends and family',
			'watchTogether.createSession' => 'Create Session',
			'watchTogether.creating' => 'Creating...',
			'watchTogether.joinSession' => 'Join Session',
			'watchTogether.joining' => 'Joining...',
			'watchTogether.controlMode' => 'Control Mode',
			'watchTogether.controlModeQuestion' => 'Who can control playback?',
			'watchTogether.hostOnly' => 'Host Only',
			'watchTogether.anyone' => 'Anyone',
			'watchTogether.hostingSession' => 'Hosting Session',
			'watchTogether.inSession' => 'In Session',
			'watchTogether.sessionCode' => 'Session Code',
			'watchTogether.hostControlsPlayback' => 'Host controls playback',
			'watchTogether.anyoneCanControl' => 'Anyone can control playback',
			'watchTogether.hostControls' => 'Host controls',
			'watchTogether.anyoneControls' => 'Anyone controls',
			'watchTogether.participants' => 'Participants',
			'watchTogether.host' => 'Host',
			'watchTogether.hostBadge' => 'HOST',
			'watchTogether.youAreHost' => 'You are the host',
			'watchTogether.watchingWithOthers' => 'Watching with others',
			'watchTogether.endSession' => 'End Session',
			'watchTogether.leaveSession' => 'Leave Session',
			'watchTogether.endSessionQuestion' => 'End Session?',
			'watchTogether.leaveSessionQuestion' => 'Leave Session?',
			'watchTogether.endSessionConfirm' => 'This will end the session for all participants.',
			'watchTogether.leaveSessionConfirm' => 'You will be removed from the session.',
			'watchTogether.endSessionConfirmOverlay' => 'This will end the watch session for all participants.',
			'watchTogether.leaveSessionConfirmOverlay' => 'You will be disconnected from the watch session.',
			'watchTogether.end' => 'End',
			'watchTogether.leave' => 'Leave',
			'watchTogether.syncing' => 'Syncing...',
			'watchTogether.joinWatchSession' => 'Join Watch Session',
			'watchTogether.enterCodeHint' => 'Enter 5-character code',
			'watchTogether.pasteFromClipboard' => 'Paste from clipboard',
			'watchTogether.pleaseEnterCode' => 'Please enter a session code',
			'watchTogether.codeMustBe5Chars' => 'Session code must be 5 characters',
			'watchTogether.joinInstructions' => 'Enter the host\'s session code to join.',
			'watchTogether.failedToCreate' => 'Failed to create session',
			'watchTogether.failedToJoin' => 'Failed to join session',
			'watchTogether.sessionCodeCopied' => 'Session code copied to clipboard',
			'watchTogether.relayUnreachable' => 'Relay server unreachable. ISP blocking may prevent Watch Together.',
			'watchTogether.reconnectingToHost' => 'Reconnecting to host...',
			'watchTogether.currentPlayback' => 'Current Playback',
			'watchTogether.joinCurrentPlayback' => 'Join Current Playback',
			'watchTogether.joinCurrentPlaybackDescription' => 'Jump back into what the host is currently watching',
			'watchTogether.failedToOpenCurrentPlayback' => 'Failed to open current playback',
			'watchTogether.participantJoined' => ({required Object name}) => '${name} joined',
			'watchTogether.participantLeft' => ({required Object name}) => '${name} left',
			'watchTogether.participantPaused' => ({required Object name}) => '${name} paused',
			'watchTogether.participantResumed' => ({required Object name}) => '${name} resumed',
			'watchTogether.participantSeeked' => ({required Object name}) => '${name} seeked',
			'watchTogether.participantBuffering' => ({required Object name}) => '${name} is buffering',
			'watchTogether.participantNeedsUpdate' => ({required Object name}) => '${name} is on an older app version — sync unavailable',
			'watchTogether.resumingWithout' => ({required Object name}) => 'Resuming without ${name}',
			'watchTogether.waitingForParticipants' => 'Waiting for others to load...',
			'watchTogether.waitingForName' => ({required Object name}) => 'Waiting for ${name}...',
			'watchTogether.recentRooms' => 'Recent Rooms',
			'watchTogether.renameRoom' => 'Rename Room',
			'watchTogether.removeRoom' => 'Remove',
			'watchTogether.guestSwitchUnavailable' => 'Couldn\'t switch — server unavailable for sync',
			'watchTogether.guestSwitchFailed' => 'Couldn\'t switch — content not found on this server',
			'watchTogether.createSessionHint' => 'Invite others with a code',
			'watchTogether.joinSessionHint' => 'Enter your host\'s code',
			'watchTogether.noRecentRooms' => 'No sessions yet',
			'watchTogether.noRecentRoomsHint' => 'A session you create or join appears here',
			'downloads.title' => 'Downloads',
			'downloads.downloadAction' => 'Download',
			'downloads.manage' => 'Manage',
			'downloads.tvShows' => 'TV Shows',
			'downloads.movies' => 'Movies',
			'downloads.noDownloads' => 'No downloads yet',
			'downloads.noDownloadsDescription' => 'Downloaded content will appear here for offline viewing',
			'downloads.downloadNow' => 'Download',
			'downloads.deleteDownload' => 'Delete download',
			'downloads.retryDownload' => 'Retry download',
			'downloads.downloadQueued' => 'Download queued',
			'downloads.waitingForNetwork' => 'Waiting for network',
			'downloads.downloadResumed' => 'Download resumed',
			'downloads.serverErrorBitrate' => 'Server error: file may exceed the remote bitrate limit',
			'downloads.storageFull' => 'Not enough storage space on this device',
			'downloads.episodesQueued' => ({required Object count}) => '${count} episodes queued for download',
			'downloads.downloadDeleted' => 'Download deleted',
			'downloads.deleteConfirm' => ({required Object title}) => 'Delete "${title}" from this device?',
			'downloads.cancelledDownloadTitle' => 'Cancelled Download',
			'downloads.cancelledDownloadMessage' => 'This download was cancelled. What would you like to do?',
			'downloads.allEpisodesAlreadyDownloaded' => 'All episodes already downloaded',
			'downloads.resumeDownload' => 'Resume download',
			'downloads.cancelledDownload' => 'Cancelled download',
			'downloads.syncingFile' => ({required Object file, required Object status}) => '${file} (syncing ${status})',
			'downloads.downloadedFileClickToComplete' => ({required Object file}) => 'Downloaded ${file} - Click to complete',
			'downloads.partialDownloadClickToComplete' => 'Partially downloaded - Click to complete',
			'downloads.deleting' => 'Deleting...',
			'downloads.deletingWithProgress' => ({required Object title, required Object current, required Object total}) => 'Deleting ${title}... (${current} of ${total})',
			'downloads.queuedTooltip' => 'Queued',
			'downloads.queuedFilesTooltip' => ({required Object files}) => 'Queued ${files}',
			'downloads.downloadingTooltip' => 'Downloading...',
			'downloads.downloadingFilesTooltip' => ({required Object files}) => 'Downloading ${files}',
			'downloads.noDownloadsTree' => 'No downloads',
			'downloads.pauseAll' => 'Pause all',
			'downloads.resumeAll' => 'Resume all',
			'downloads.deleteAll' => 'Delete all',
			'downloads.selectVersion' => 'Select Version',
			'downloads.allEpisodes' => 'All episodes',
			'downloads.unwatchedOnly' => 'Unwatched only',
			'downloads.nextNUnwatched' => ({required Object count}) => 'Next ${count} unwatched',
			'downloads.customAmount' => 'Custom amount...',
			'downloads.includeSpecials' => 'Include Specials',
			'downloads.howManyEpisodes' => 'How many episodes?',
			'downloads.itemsQueued' => ({required Object count}) => '${count} items queued for download',
			'downloads.keepSynced' => 'Keep synced',
			'downloads.downloadOnce' => 'Download once',
			'downloads.keepNUnwatched' => ({required Object count}) => 'Keep ${count} unwatched',
			'downloads.editSyncRule' => 'Edit sync rule',
			'downloads.removeSyncRule' => 'Remove sync rule',
			'downloads.removeSyncRuleConfirm' => ({required Object title}) => 'Stop syncing "${title}"? Downloaded episodes will be kept.',
			'downloads.syncRuleCreated' => ({required Object count}) => 'Sync rule created — keeping ${count} unwatched episodes',
			'downloads.syncRuleUpdated' => 'Sync rule updated',
			'downloads.syncRuleRemoved' => 'Sync rule removed',
			'downloads.syncedNewEpisodes' => ({required Object count, required Object title}) => 'Synced ${count} new episodes for ${title}',
			'downloads.syncedNewEpisodesAcrossShows' => ({required Object count, required Object shows}) => 'Synced ${count} new episodes across ${shows} shows',
			'downloads.activeSyncRules' => 'Sync rules',
			'downloads.noSyncRules' => 'No sync rules',
			'downloads.manageSyncRule' => 'Manage sync',
			'downloads.editEpisodeCount' => 'Episode count',
			'downloads.editSyncFilter' => 'Sync filter',
			'downloads.syncAllItems' => 'Syncing all items',
			'downloads.syncUnwatchedItems' => 'Syncing unwatched items',
			'downloads.syncRuleServerContext' => ({required Object server, required Object status}) => 'Server: ${server} • ${status}',
			'downloads.syncRuleAvailable' => 'Available',
			'downloads.syncRuleOffline' => 'Offline',
			'downloads.syncRuleSignInRequired' => 'Sign in required',
			'downloads.syncRuleNotAvailableForProfile' => 'Not available for current profile',
			'downloads.syncRuleUnknownServer' => 'Unknown server',
			'downloads.syncRuleListCreated' => 'Sync rule created',
			'shaders.title' => 'Shaders',
			'shaders.noShaderDescription' => 'No video enhancement',
			'shaders.nvscalerDescription' => 'NVIDIA image scaling for sharper video',
			'shaders.artcnnVariantNeutral' => 'Neutral',
			'shaders.artcnnVariantDenoise' => 'Denoise',
			'shaders.artcnnVariantDenoiseSharpen' => 'Denoise + Sharpen',
			'shaders.qualityFast' => 'Fast',
			'shaders.qualityHQ' => 'High Quality',
			'shaders.mode' => 'Mode',
			'shaders.importShader' => 'Import Shader',
			'shaders.customShaderDescription' => 'Custom GLSL shader',
			'shaders.shaderImported' => 'Shader imported',
			'shaders.shaderImportFailed' => 'Failed to import shader',
			'shaders.deleteShader' => 'Delete Shader',
			'shaders.deleteShaderConfirm' => ({required Object name}) => 'Delete "${name}"?',
			'companionRemote.title' => 'Companion Remote',
			'companionRemote.myPleyaSubtitle' => 'Control a TV or computer',
			'companionRemote.connectedTo' => ({required Object name}) => 'Connected to ${name}',
			'companionRemote.unknownDevice' => 'Unknown Device',
			'companionRemote.session.startingServer' => 'Starting remote server...',
			'companionRemote.session.failedToCreate' => 'Failed to start remote server:',
			'companionRemote.session.hostAddress' => 'Host Address',
			'companionRemote.session.connected' => 'Connected',
			'companionRemote.session.serverRunning' => 'Remote server active',
			'companionRemote.session.serverStopped' => 'Remote server stopped',
			'companionRemote.session.serverRunningDescription' => 'Mobile devices on your network can connect to this app',
			'companionRemote.session.serverStoppedDescription' => 'Start the server to allow mobile devices to connect',
			'companionRemote.session.usePhoneToControl' => 'Use your mobile device to control this app',
			'companionRemote.session.startServer' => 'Start Server',
			'companionRemote.session.stopServer' => 'Stop Server',
			'companionRemote.session.minimize' => 'Minimize',
			'companionRemote.pairing.discoveryDescription' => 'Pleya devices with the same Plex, Jellyfin or Pleya Server account appear here',
			'companionRemote.pairing.hostAddressHint' => '192.168.1.100:48632',
			'companionRemote.pairing.connecting' => 'Connecting...',
			'companionRemote.pairing.searchingForDevices' => 'Looking for devices...',
			'companionRemote.pairing.noDevicesFound' => 'No devices found on your network',
			'companionRemote.pairing.noDevicesHint' => 'Open Pleya on an Apple TV or computer and use the same WiFi',
			'companionRemote.pairing.availableDevices' => 'Available Devices',
			'companionRemote.pairing.manualConnection' => 'Manual Connection',
			'companionRemote.pairing.cryptoInitFailed' => 'Couldn\'t start a secure connection. This profile needs a Plex, Jellyfin or Pleya Server account. A Pleya Server also has to be reachable.',
			'companionRemote.pairing.validationHostRequired' => 'Please enter host address',
			'companionRemote.pairing.validationHostFormat' => 'Format must be IP:port (e.g., 192.168.1.100:48632)',
			'companionRemote.pairing.connectionTimedOut' => 'Connection timed out. Use the same network on both devices.',
			'companionRemote.pairing.sessionNotFound' => 'Device not found. Make sure Pleya is running on the host.',
			'companionRemote.pairing.authFailed' => 'Authentication failed. Use the same Plex, Jellyfin or Pleya Server account on both devices.',
			'companionRemote.pairing.failedToConnect' => 'Failed to connect',
			'companionRemote.remote.disconnectConfirm' => 'Do you want to disconnect from the remote session?',
			'companionRemote.remote.reconnecting' => 'Reconnecting...',
			'companionRemote.remote.attemptOf' => ({required Object current}) => 'Attempt ${current} of 5',
			'companionRemote.remote.retryNow' => 'Retry Now',
			'companionRemote.remote.tabRemote' => 'Remote',
			'companionRemote.remote.tabPlay' => 'Play',
			'companionRemote.remote.tabMore' => 'More',
			'companionRemote.remote.menu' => 'Menu',
			'companionRemote.remote.tabNavigation' => 'Tab Navigation',
			'companionRemote.remote.tabDiscover' => 'Discover',
			'companionRemote.remote.tabLibraries' => 'Libraries',
			'companionRemote.remote.tabSearch' => 'Search',
			'companionRemote.remote.tabDownloads' => 'Downloads',
			'companionRemote.remote.tabSettings' => 'Settings',
			'companionRemote.remote.previous' => 'Previous',
			'companionRemote.remote.playPause' => 'Play/Pause',
			'companionRemote.remote.next' => 'Next',
			'companionRemote.remote.seekBack' => 'Seek Back',
			'companionRemote.remote.stop' => 'Stop',
			'companionRemote.remote.seekForward' => 'Seek Fwd',
			'companionRemote.remote.volume' => 'Volume',
			'companionRemote.remote.volumeDown' => 'Down',
			'companionRemote.remote.volumeUp' => 'Up',
			'companionRemote.remote.fullscreen' => 'Fullscreen',
			'companionRemote.remote.subtitles' => 'Subtitles',
			'companionRemote.remote.audio' => 'Audio',
			'companionRemote.remote.searchHint' => 'Search on desktop...',
			'companionRemote.errors.noNetworkInterface' => 'No network interface found',
			'companionRemote.errors.authenticationFailed' => 'Authentication failed',
			'companionRemote.errors.joinTimedOut' => 'Timed out joining session',
			'companionRemote.errors.failedToConnectAnyAddress' => 'Failed to connect to any address',
			'companionRemote.errors.connectionLostAfterAttempts' => ({required Object attempts}) => 'Connection lost after ${attempts} attempts',
			'companionRemote.errors.connectionLost' => 'Connection lost',
			'videoSettings.playbackSpeed' => 'Playback Speed',
			'videoSettings.zoom' => 'Zoom',
			'videoSettings.sleepTimer' => 'Sleep Timer',
			'videoSettings.audioSync' => 'Audio Delay',
			'videoSettings.subtitleSync' => 'Subtitle Delay',
			'videoSettings.hdr' => 'HDR',
			'videoSettings.audioOutput' => 'Audio Output',
			'videoSettings.performanceOverlay' => 'Performance Overlay',
			'videoSettings.audioPassthrough' => 'Audio Passthrough',
			'videoSettings.audioOutputTitle' => 'Audio Output Mode',
			'videoSettings.audioOutputModes.auto' => 'Auto',
			'videoSettings.audioOutputModes.passthrough' => 'Passthrough',
			'videoSettings.audioOutputModes.pcm' => 'PCM (decode)',
			'videoSettings.audioOutputDecisions.passthrough' => 'Dolby bitstream',
			'videoSettings.audioOutputDecisions.pcmMultichannel' => 'PCM multichannel',
			'videoSettings.audioOutputDecisions.pcmStereo' => 'PCM stereo',
			'videoSettings.audioOutputModeDescriptions.auto' => 'Widens to multichannel where the output allows it; never bitstreams',
			'videoSettings.audioOutputModeDescriptions.passthrough' => 'Always send Dolby untouched to the receiver',
			'videoSettings.audioOutputModeDescriptions.pcm' => 'Always decode in the app',
			'videoSettings.audioOutputRendering.monoStereo' => 'Stereo',
			'videoSettings.audioOutputRendering.surround' => 'Surround',
			'videoSettings.audioOutputRendering.spatialAudio' => 'Spatial Audio',
			'videoSettings.audioOutputRendering.dolbyAudio' => 'Dolby Audio',
			'videoSettings.audioOutputRendering.dolbyAtmos' => 'Dolby Atmos',
			'videoSettings.audioOutputNow' => ({required Object mode}) => 'now: ${mode}',
			'videoSettings.audioNormalization' => 'Normalize Loudness',
			'videoSettings.audioNormalizationSuspended' => 'Dolby passthrough is running, so audio processing is off. Your receiver sets the level.',
			_ => null,
		} ?? switch (path) {
			'videoSettings.audioPriorityTitle' => 'Priority',
			'videoSettings.audioPriorities.evenVolume' => 'Even volume',
			'videoSettings.audioPriorities.originalDolby' => 'Original Dolby Atmos',
			'videoSettings.audioLevelVolume' => 'Even out volume',
			'videoSettings.audioLevelVolumeDescription' => 'Brings every title to the same level as the rest of your TV',
			'videoSettings.audioReduceLoudSounds' => 'Reduce loud sounds',
			'videoSettings.audioReduceLoudSoundsDescription' => 'Narrows the gap between dialogue and loud effects',
			'videoSettings.tryLowerQuality' => 'Try lower quality',
			'videoSettings.audioPassthroughUnavailable' => 'This output can\'t take a Dolby bitstream — switched to decoded audio.',
			'performanceOverlay.color' => 'Color',
			'performanceOverlay.performance' => 'Performance',
			'performanceOverlay.buffer' => 'Buffer',
			'performanceOverlay.app' => 'App',
			'performanceOverlay.decoder' => 'Decoder',
			'performanceOverlay.rawDecoder' => 'Raw Decoder',
			'performanceOverlay.tunneling' => 'Tunneling',
			'performanceOverlay.aspect' => 'Aspect',
			'performanceOverlay.rotation' => 'Rotation',
			'performanceOverlay.dvSource' => 'DV Source',
			'performanceOverlay.dvPath' => 'DV Path',
			'performanceOverlay.p7Conversion' => 'P7 Conv',
			'performanceOverlay.sampleRate' => 'Sample Rate',
			'performanceOverlay.audioDriver' => 'Audio Driver',
			'performanceOverlay.audioOutFormat' => 'Out Format',
			'performanceOverlay.audioRequested' => 'Requested',
			'performanceOverlay.audioActual' => 'Actual',
			'performanceOverlay.audioMeasuring' => 'measuring…',
			'performanceOverlay.audioBitstream' => 'bitstream',
			'performanceOverlay.audioFellBack' => 'fell back',
			'performanceOverlay.audioFilters' => 'Filters',
			'performanceOverlay.audioFiltersNone' => 'none',
			'performanceOverlay.volume' => 'Volume',
			'performanceOverlay.pixelFormat' => 'Pixel Fmt',
			'performanceOverlay.hwFormat' => 'HW Fmt',
			'performanceOverlay.matrix' => 'Matrix',
			'performanceOverlay.primaries' => 'Primaries',
			'performanceOverlay.transfer' => 'Transfer',
			'performanceOverlay.renderFps' => 'Render FPS',
			'performanceOverlay.displayFps' => 'Display FPS',
			'performanceOverlay.avSync' => 'A/V Sync',
			'performanceOverlay.dropped' => 'Dropped',
			'performanceOverlay.dvRpus' => 'DV RPUs',
			'performanceOverlay.dvRpuAverage' => 'DV RPU Avg',
			'performanceOverlay.dvSampleAverage' => 'DV Sample Avg',
			'performanceOverlay.maxLuma' => 'Max Luma',
			'performanceOverlay.minLuma' => 'Min Luma',
			'performanceOverlay.maxCll' => 'MaxCLL',
			'performanceOverlay.maxFall' => 'MaxFALL',
			'performanceOverlay.cacheUsed' => 'Cache Used',
			'performanceOverlay.cacheLimit' => 'Cache Limit',
			'performanceOverlay.speed' => 'Speed',
			'performanceOverlay.player' => 'Player',
			'performanceOverlay.memory' => 'Memory',
			'performanceOverlay.uiFps' => 'UI FPS',
			'externalPlayer.title' => 'External Player',
			'externalPlayer.useExternalPlayer' => 'Use External Player',
			'externalPlayer.useExternalPlayerDescription' => 'Open videos in another app',
			'externalPlayer.selectPlayer' => 'Select Player',
			'externalPlayer.customPlayers' => 'Custom Players',
			'externalPlayer.systemDefault' => 'System Default',
			'externalPlayer.addCustomPlayer' => 'Add Custom Player',
			'externalPlayer.playerName' => 'Player Name',
			'externalPlayer.playerNameHint' => 'My Player',
			'externalPlayer.playerCommand' => 'Command',
			'externalPlayer.playerPackage' => 'Package Name',
			'externalPlayer.playerUrlScheme' => 'URL Scheme',
			'externalPlayer.off' => 'Off',
			'externalPlayer.launchFailed' => 'Failed to open external player',
			'externalPlayer.appNotInstalled' => ({required Object name}) => '${name} is not installed',
			'externalPlayer.playInExternalPlayer' => 'Play in External Player',
			'metadataEdit.editMetadata' => 'Edit...',
			'metadataEdit.screenTitle' => 'Edit Metadata',
			'metadataEdit.basicInfo' => 'Basic Info',
			'metadataEdit.artwork' => 'Artwork',
			'metadataEdit.advancedSettings' => 'Advanced Settings',
			'metadataEdit.title' => 'Title',
			'metadataEdit.sortTitle' => 'Sort Title',
			'metadataEdit.originalTitle' => 'Original Title',
			'metadataEdit.releaseDate' => 'Release Date',
			'metadataEdit.contentRating' => 'Content Rating',
			'metadataEdit.studio' => 'Studio',
			'metadataEdit.tagline' => 'Tagline',
			'metadataEdit.summary' => 'Summary',
			'metadataEdit.poster' => 'Poster',
			'metadataEdit.background' => 'Background',
			'metadataEdit.logo' => 'Logo',
			'metadataEdit.squareArt' => 'Square Art',
			'metadataEdit.selectPoster' => 'Select Poster',
			'metadataEdit.selectBackground' => 'Select Background',
			'metadataEdit.selectLogo' => 'Select Logo',
			'metadataEdit.selectSquareArt' => 'Select Square Art',
			'metadataEdit.fromUrl' => 'From URL',
			'metadataEdit.uploadFile' => 'Upload File',
			'metadataEdit.enterImageUrl' => 'Enter image URL',
			'metadataEdit.imageUrl' => 'Image URL',
			'metadataEdit.metadataUpdated' => 'Metadata updated',
			'metadataEdit.metadataUpdateFailed' => 'Failed to update metadata',
			'metadataEdit.artworkUpdated' => 'Artwork updated',
			'metadataEdit.artworkUpdateFailed' => 'Failed to update artwork',
			'metadataEdit.noArtworkAvailable' => 'No artwork available',
			'metadataEdit.notSet' => 'Not set',
			'metadataEdit.libraryDefault' => 'Library default',
			'metadataEdit.accountDefault' => 'Account default',
			'metadataEdit.seriesDefault' => 'Series default',
			'metadataEdit.episodeSorting' => 'Episode Sorting',
			'metadataEdit.oldestFirst' => 'Oldest first',
			'metadataEdit.newestFirst' => 'Newest first',
			'metadataEdit.keep' => 'Keep',
			'metadataEdit.allEpisodes' => 'All episodes',
			'metadataEdit.latestEpisodes' => ({required Object count}) => '${count} latest episodes',
			'metadataEdit.latestEpisode' => 'Latest episode',
			'metadataEdit.episodesAddedPastDays' => ({required Object count}) => 'Episodes added in the past ${count} days',
			'metadataEdit.deleteAfterPlaying' => 'Delete Episodes After Playing',
			'metadataEdit.never' => 'Never',
			'metadataEdit.afterADay' => 'After a day',
			'metadataEdit.afterAWeek' => 'After a week',
			'metadataEdit.afterAMonth' => 'After a month',
			'metadataEdit.onNextRefresh' => 'On next refresh',
			'metadataEdit.seasons' => 'Seasons',
			'metadataEdit.show' => 'Show',
			'metadataEdit.hide' => 'Hide',
			'metadataEdit.episodeOrdering' => 'Episode Ordering',
			'metadataEdit.tmdbAiring' => 'The Movie Database (Aired)',
			'metadataEdit.tvdbAiring' => 'TheTVDB (Aired)',
			'metadataEdit.tvdbAbsolute' => 'TheTVDB (Absolute)',
			'metadataEdit.metadataLanguage' => 'Metadata Language',
			'metadataEdit.useOriginalTitle' => 'Use Original Title',
			'metadataEdit.preferredAudioLanguage' => 'Preferred Audio Language',
			'metadataEdit.preferredSubtitleLanguage' => 'Preferred Subtitle Language',
			'metadataEdit.subtitleMode' => 'Auto-Select Subtitle Mode',
			'metadataEdit.manuallySelected' => 'Manually selected',
			'metadataEdit.shownWithForeignAudio' => 'Shown with foreign audio',
			'metadataEdit.alwaysEnabled' => 'Always enabled',
			'metadataEdit.tags' => 'Tags',
			'metadataEdit.addTag' => 'Add tag',
			'metadataEdit.genre' => 'Genre',
			'metadataEdit.director' => 'Director',
			'metadataEdit.writer' => 'Writer',
			'metadataEdit.producer' => 'Producer',
			'metadataEdit.country' => 'Country',
			'metadataEdit.collection' => 'Collection',
			'metadataEdit.label' => 'Label',
			'metadataEdit.style' => 'Style',
			'metadataEdit.mood' => 'Mood',
			'matchScreen.match' => 'Match...',
			'matchScreen.fixMatch' => 'Fix Match...',
			'matchScreen.unmatch' => 'Unmatch',
			'matchScreen.unmatchConfirm' => 'Clear this match? Plex treats it as unmatched until rematched.',
			'matchScreen.unmatchSuccess' => 'Item unmatched',
			'matchScreen.unmatchFailed' => 'Failed to unmatch item',
			'matchScreen.matchApplied' => 'Match applied',
			'matchScreen.matchFailed' => 'Failed to apply match',
			'matchScreen.titleHint' => 'Title',
			'matchScreen.yearHint' => 'Year',
			'matchScreen.search' => 'Search',
			'matchScreen.noMatchesFound' => 'No matches found',
			'serverTasks.title' => 'Server Tasks',
			'serverTasks.failedToLoad' => 'Failed to load tasks',
			'serverTasks.noTasks' => 'No tasks running',
			'seerr.title' => 'Requests',
			'seerr.hubSubtitle' => 'Request movies and shows from your Jellyseerr or Overseerr server.',
			'seerr.notConfigured' => 'Not configured',
			'seerr.serverUrl' => 'Server URL',
			'seerr.serverUrlHint' => 'https://requests.example.com',
			'seerr.authMode' => 'Sign-in method',
			'seerr.authPlex' => 'Sign in with Plex',
			'seerr.authPlexSubtitle' => 'One-tap using your existing Plex login.',
			'seerr.authLocal' => 'Email and password',
			'seerr.authApiKey' => 'API key',
			'seerr.email' => 'Email',
			'seerr.password' => 'Password',
			'seerr.apiKey' => 'API key',
			'seerr.apiKeyHint' => 'From Settings → General on your server',
			'seerr.adminAttributionNote' => 'API-key mode files requests as the admin user. Sign in with Plex for per-user attribution.',
			'seerr.setupOnDesktopNote' => 'Tip: this is easier to set up on your phone or computer.',
			'seerr.testConnection' => 'Test connection',
			'seerr.save' => 'Save',
			'seerr.disconnect' => 'Disconnect',
			'seerr.disconnectConfirm' => 'Disconnect requests server?',
			'seerr.disconnectConfirmBody' => 'Pleya will stop sending requests. You can reconnect any time.',
			'seerr.connectedAs' => ({required Object name}) => 'Signed in as ${name}',
			'seerr.serverVersion' => ({required Object version}) => 'Server version ${version}',
			'seerr.permissionAdmin' => 'Administrator',
			'seerr.permissionManage' => 'Can approve requests',
			'seerr.permissionRequest' => 'Can request',
			'seerr.request' => 'Request',
			'seerr.requested' => 'Requested',
			'seerr.requestAgain' => 'Request',
			'seerr.processing' => 'Processing',
			'seerr.partiallyAvailable' => 'Partially available',
			'seerr.available' => 'Available',
			'seerr.alreadyRequested' => 'Already requested',
			'seerr.blocklisted' => 'Blocklisted',
			'seerr.pending' => 'Pending',
			'seerr.approved' => 'Approved',
			'seerr.declined' => 'Declined',
			'seerr.failed' => 'Failed',
			'seerr.completed' => 'Completed',
			'seerr.requestConfirm' => ({required Object title}) => 'Request "${title}"?',
			'seerr.requestMovie' => 'Request movie',
			'seerr.requestSuccess' => 'Requested',
			'seerr.requestFailed' => 'Request failed. Try again.',
			'seerr.selectSeasons' => 'Select seasons',
			'seerr.season' => ({required Object number}) => 'Season ${number}',
			'seerr.allSeasons' => 'All seasons',
			'seerr.seasonsRange' => ({required Object range}) => 'Seasons ${range}',
			'seerr.seasonsCount' => ({required Object count}) => '${count} seasons',
			'seerr.requestedBy' => ({required Object name}) => 'Requested by ${name}',
			'seerr.fourK' => 'Request in 4K',
			'seerr.fourKBadge' => '4K',
			'seerr.percentMatch' => ({required Object percent}) => '${percent}% match',
			'seerr.quotaRemaining' => ({required Object remaining, required Object limit}) => '${remaining} of ${limit} requests left',
			'seerr.quotaUnlimited' => 'Unlimited requests',
			'seerr.advancedOptions' => 'Advanced options',
			'seerr.server' => 'Server',
			'seerr.qualityProfile' => 'Quality profile',
			'seerr.rootFolder' => 'Root folder',
			'seerr.myRequests' => 'My requests',
			'seerr.allRequests' => 'All requests',
			'seerr.filterAll' => 'All',
			'seerr.filterPending' => 'Pending',
			'seerr.filterApproved' => 'Approved',
			'seerr.filterAvailable' => 'Available',
			'seerr.filterMovies' => 'Movies',
			'seerr.filterShows' => 'Shows',
			'seerr.approve' => 'Approve',
			'seerr.decline' => 'Decline',
			'seerr.edit' => 'Edit',
			'seerr.cancelRequest' => 'Cancel request',
			'seerr.cancelRequestConfirm' => 'Cancel this request?',
			'seerr.discoverTitle' => 'Discover on Requests',
			'seerr.trending' => 'Trending',
			'seerr.popularMovies' => 'Popular movies',
			'seerr.popularTv' => 'Popular shows',
			'seerr.upcoming' => 'Upcoming',
			'seerr.recommendations' => 'Recommendations',
			'seerr.cast' => 'Cast',
			'seerr.loadMore' => 'Load more',
			'seerr.searchOnSeerr' => 'Not in your library? Search on Jellyseerr / Overseerr',
			'seerr.searchOnSeerrShort' => 'Search on Requests',
			'seerr.noResults' => 'No results found.',
			'seerr.errorAuth' => 'Sign-in failed. Check your credentials.',
			'seerr.errorForbidden' => 'You don\'t have permission for that.',
			'seerr.errorNetwork' => 'Couldn\'t reach the server. Check the URL.',
			'seerr.errorGeneric' => 'Something went wrong. Try again.',
			'seerr.searchPlaceholder' => 'Search for a movie or show to request',
			'seerr.byStreamingService' => 'By streaming service',
			'seerr.showAll' => 'Show all',
			'seerr.kindMovie' => 'Movie',
			'seerr.kindShow' => 'Show',
			'seerr.requestCount' => ({required Object count}) => '${count} requests',
			'seerr.oneRequest' => '1 request',
			'seerr.railKind' => 'Type',
			'seerr.railGenre' => 'Genre',
			'seerr.railStatus' => 'Status',
			'seerr.allGenres' => 'All genres',
			'seerr.filterDeclined' => 'Declined',
			'seerr.discoverNow' => 'Popular now',
			'seerr.noRequestsInFilter' => ({required Object status}) => 'No requests are ${status} right now.',
			'seerr.noRequestsYet' => 'Nothing has been requested yet.',
			'seerr.fourKNotAllowedMovie' => '4K is not allowed for movies on this account.',
			'seerr.fourKNotAllowedShow' => '4K is not allowed for shows on this account.',
			'seerr.quotaUnknown' => 'Limit unknown. The server decides when you submit.',
			'seerr.quotaReached' => 'You have reached your limit. The server will not take another request now.',
			'seerr.noRequestRight' => 'This profile is not allowed to request.',
			'seerr.checkStatus' => 'Check status',
			'seerr.requestUncertainTitle' => 'Not sure the request arrived',
			'seerr.requestUncertainBody' => 'The connection dropped after the request was sent. Check the status first. Your choices stay as they are.',
			'seerr.requestStillAbsent' => 'The server does not have this request. You can submit again.',
			'seerr.statusCheckFailed' => 'The status could not be read. Try again.',
			'seerr.requestRefusedTitle' => 'The server refused the request',
			'seerr.requestRefusedForbidden' => 'You lack the rights for this, or your limit is reached. Nothing was requested.',
			'seerr.requestRefusedDuplicate' => 'This title has already been requested. No second request was made.',
			'seerr.requestDoneBody' => 'The request is in your requests and the status of the title has been reloaded.',
			'seerr.requestDoneSeasons' => ({required Object seasons}) => 'Requested: ${seasons}.',
			'seerr.requestSeason' => ({required Object number}) => 'Request season ${number}',
			'seerr.requestSeasons' => ({required Object count}) => 'Request ${count} seasons',
			'seerr.seasonsChosen' => ({required Object count, required Object total}) => '${count} of ${total} chosen',
			'seerr.episodeCount' => ({required Object count}) => '${count} episodes',
			'seerr.targetUnavailableTitle' => 'Server options not loaded',
			'seerr.targetUnavailableBody' => 'Profile and root folder could not be fetched. You can still submit with the request server\'s defaults.',
			'seerr.requestWithServerDefault' => 'Request with server default',
			'seerr.no4kServerTitle' => 'No 4K server configured',
			'seerr.no4kServerBody' => 'Turn 4K off to request in HD.',
			'seerr.noDefaultServerTitle' => 'No default server for this quality',
			'seerr.noDefaultServerBody' => 'The request server has no default instance to send this request to. Ask the admin of the server to set one.',
			'seerr.serverDefault' => 'Server default',
			'seerr.adminOnly' => 'administrators only',
			'seerr.editRequest' => 'Edit request',
			'seerr.saveChange' => 'Save change',
			'seerr.saving' => 'Saving...',
			'seerr.qualityFourK' => 'Quality: 4K',
			'seerr.qualityHd' => 'Quality: standard (HD)',
			'seerr.editQualityFixed' => 'The quality is fixed once requested. Cancel the request and request again to switch.',
			'seerr.editNotPendingTitle' => 'Editing is no longer possible',
			'seerr.editNotPendingBody' => 'Only a pending request can be changed. After that the server decides.',
			'seerr.editNothingToEdit' => 'There is nothing you can change on this request here.',
			'seerr.editForbiddenTitle' => 'You don\'t have permission for that',
			'seerr.editForbiddenBody' => 'The server refused the change. The request is as it was.',
			'seerr.editUncertainTitle' => 'Not sure the change was saved',
			'seerr.editUncertainBody' => 'The connection dropped after the change was sent. Check the status first. Your choice stays as it is.',
			'seerr.editStillOld' => 'The server still has the old request. You can save again.',
			'seerr.editNothingSaved' => 'The server changed nothing: none of the chosen seasons can still be requested.',
			'seerr.editKeepOneSeason' => 'Choose at least one season. Cancel the request to drop it entirely.',
			'seerr.editSaved' => 'Change saved',
			'seerr.editLoadFailed' => 'The request could not be read.',
			'seerr.inThisRequest' => 'In this request',
			'seerr.openTitle' => 'Open title',
			'seerr.moreActions' => 'More actions',
			'seerr.actionsNotPending' => 'This request is no longer pending, so there is nothing to decide.',
			'seerr.actionsNoRight' => 'You have no rights to change this request.',
			'seerr.ownRequest' => 'your request',
			'seerr.actionBusy' => 'Working',
			'seerr.actionFailed' => 'The action failed. The list has been reloaded.',
			'seerr.actionUncertain' => 'Not sure the action went through. The list has been reloaded.',
			'seerr.requestCancelled' => 'Request cancelled',
			'seerr.countsOwnScopeNote' => 'Counts are only known for all requests.',
			'seerr.countsNotLoaded' => 'Counts not loaded.',
			'seerr.filterUnsupportedTitle' => ({required Object status}) => 'This server cannot filter on ${status}',
			'seerr.filterUnsupportedBody' => 'It answered with requests in another status. Choose a different filter.',
			'seerr.ownScopeUnknown' => 'Your requests account is not known. Reconnect Requests in settings.',
			'seerr.noOwnRequestsYet' => 'You have not requested anything yet.',
			'seerr.discoverAction' => 'Discover',
			'seerr.loadMoreFailed' => 'Loading more failed',
			'seerr.myRequest' => 'My request',
			'seerr.refreshStatus' => 'Refresh status',
			'seerr.requestMoreSeasons' => 'Request more seasons',
			'seerr.openInLibrary' => 'Open in library',
			'seerr.searchInLibrary' => 'Search in library',
			'seerr.statusNotRefreshed' => 'Status not refreshed. What you see may be out of date.',
			'seerr.requestDeclinedNote' => 'Your request was declined.',
			'seerr.notConfiguredBody' => 'Connect a Jellyseerr or Overseerr server to request titles.',
			'seerr.setUp' => 'Set up',
			'seerr.searchIncomplete' => 'Requests did not answer. Only your library was searched.',
			'seerr.viaRequests' => 'Via Requests',
			'seerr.searchIncompleteTitle' => 'Requests could not search',
			'seerr.editNotAllSaved' => 'The server did not store the change as asked. Check your choice and save again.',
			'seerr.statusNotProven' => 'The server\'s answer does not show whether it arrived. Nothing is sent again until it does.',
			'seerr.statusUnknownBadge' => 'Status unknown',
			'seerr.storedTargetUnlisted' => 'The stored target is no longer offered by the server. It stays as it is unless you choose another.',
			'seerr.filterUnsupportedBySource' => 'Requests cannot filter on this status, so no list is shown under that name.',
			'seerr.railScope' => 'Scope',
			'seerr.requestNotInOwnList' => 'That request is no longer in your own list. It may have been handled or removed.',
			'seerr.cockpit.waitingOnYou' => 'Waiting on you',
			'seerr.cockpit.waitingForApproval' => 'Waiting for approval',
			'seerr.cockpit.inProgress' => 'On the way',
			'seerr.cockpit.handled' => 'Handled',
			'seerr.cockpit.oldestFirst' => 'oldest first',
			'seerr.cockpit.tilePending' => 'waiting on you',
			'seerr.cockpit.tileInProgress' => 'on the way',
			'seerr.cockpit.tileIssues' => 'open reports',
			'seerr.cockpit.approveSelected' => ({required Object n}) => 'Approve ${n}',
			'seerr.cockpit.approvedMany' => ({required Object n}) => '${n} approved',
			'seerr.cockpit.approvedSome' => ({required Object ok, required Object failed}) => '${ok} approved, ${failed} not',
			'seerr.cockpit.swipeHint' => 'Swipe right to approve, left to decline',
			'seerr.cockpit.declineConfirm' => 'Decline this request?',
			'seerr.cockpit.select' => ({required Object title}) => 'Select ${title}',
			'seerr.cockpit.ageDays' => ({required Object n}) => '${n}d',
			'seerr.cockpit.ageHours' => ({required Object n}) => '${n}h',
			'seerr.cockpit.ageMinutes' => ({required Object n}) => '${n}m',
			'seerr.cockpit.factSeasons' => 'Seasons',
			'seerr.cockpit.factQuality' => 'Quality',
			'seerr.cockpit.factRequested' => 'Requested',
			'seerr.cockpit.factInPleya' => 'Already in Pleya',
			'seerr.cockpit.factLimit' => ({required Object name}) => '${name}\'s limit',
			'seerr.cockpit.limitUsed' => ({required Object used, required Object limit}) => '${used} of ${limit} used',
			'seerr.cockpit.qualityStandard' => 'Standard',
			'seerr.cockpit.inPleyaNo' => 'Not yet',
			'seerr.cockpit.inPleyaPartly' => 'Partly',
			'seerr.cockpit.inPleyaYes' => 'Yes',
			'seerr.cockpit.toCheck' => 'To check',
			'tautulli.title' => 'Tautulli',
			'tautulli.subtitle' => 'Tautulli tracks who watches what on your Plex server. Connect it to see viewers, statistics and live activity inside Pleya.',
			'tautulli.adminOnlyNote' => 'Tautulli has one key that opens its whole admin API, so it stays on this device and only you see what it reports. The people you share your server with are not affected and need to set up nothing.',
			'tautulli.useHistoryForRecommendations' => 'Use history for recommendations',
			'tautulli.useHistoryForRecommendationsDescription' => 'Uses viewing history from this Tautulli server to improve personal recommendations for every profile on this device. Each profile only ever gets its own history, and processing stays local in Pleya.',
			'tautulli.integrationConflictNote' => 'Two different Tautulli pairings were found for this server, so history is not being used until you reconnect the one you want to keep.',
			'tautulli.serverUrl' => 'Tautulli address',
			'tautulli.serverUrlHint' => 'http://192.168.1.10:8181 or https://tautulli.example.com',
			'tautulli.authMode' => 'How to connect',
			'tautulli.modeDevice' => 'Device token',
			'tautulli.modeDeviceHelp' => 'In Tautulli, open Settings, Tautulli Remote App, and register a device. Paste the generated token here within five minutes. Your permanent API key stays out of the app, and you can revoke this one device later.',
			'tautulli.modeApiKey' => 'API key',
			'tautulli.modeApiKeyHelp' => 'The permanent key from Settings, Web Interface. It grants full access to Tautulli, so use it only if the device token does not work for you.',
			'tautulli.deviceToken' => 'Device token',
			'tautulli.apiKey' => 'API key',
			'tautulli.testConnection' => 'Test connection',
			'tautulli.save' => 'Save',
			'tautulli.connected' => 'Connected',
			'tautulli.disconnect' => 'Disconnect',
			'tautulli.disconnectConfirm' => 'Disconnect Tautulli?',
			'tautulli.disconnectConfirmBody' => 'Pleya forgets the address and the token. Viewers, statistics and live activity disappear until you connect again.',
			'tautulli.setupOnDesktopNote' => 'Easier on your phone or computer: the address and token are long to type with a remote.',
			'tautulli.errorNetwork' => 'Could not reach Tautulli. Check the address and whether it is reachable from this device.',
			'tautulli.errorAuth' => 'Tautulli rejected this key.',
			'tautulli.errorTokenExpired' => 'Tautulli rejected this token. A device token is only valid for five minutes, so generate a new one and try again.',
			'tautulli.errorModeMismatch' => 'Tautulli rejected this token, and it looks like your permanent API key rather than a device token. Switch to API key above, or register a device in Tautulli and paste that token.',
			'tautulli.errorUrlRequired' => 'Enter the address of your Tautulli server.',
			'tautulli.errorTokenRequired' => 'Enter a token.',
			'tautulli.errorNotTautulli' => 'Something answered at that address, but it was not Tautulli. Check the address and the base path, and whether a login page sits in front of it.',
			'tautulli.errorServer' => ({required Object code}) => 'Tautulli reported a server error (HTTP ${code}).',
			'tautulli.errorGeneric' => 'Connecting failed.',
			'nowWatching.title' => 'Now watching',
			'nowWatching.tooltip' => 'See who is watching now',
			'nowWatching.streams' => ({required Object count}) => '${count} streams',
			'nowWatching.oneStream' => '1 stream',
			'nowWatching.transcoding' => ({required Object count}) => '${count} transcoding',
			'nowWatching.directPlay' => 'Direct play',
			'nowWatching.directStream' => 'Direct stream',
			'nowWatching.transcode' => 'Transcode',
			'nowWatching.paused' => 'Paused',
			'nowWatching.remaining' => ({required Object time}) => '${time} left',
			'nowWatching.watchingNow' => ({required Object name}) => '${name} is watching this now',
			'nowWatching.hardware' => 'Hardware',
			'nowWatching.onLan' => 'On your network',
			'nowWatching.onWan' => 'Remote',
			'nowWatching.unavailable' => 'Tautulli did not answer',
			'nowWatching.sidebarLabel' => 'Now watching',
			'trakt.title' => 'Trakt',
			'trakt.connected' => 'Connected',
			'trakt.connectedAs' => ({required Object username}) => 'Connected as @${username}',
			'trakt.disconnectConfirm' => 'Disconnect Trakt account?',
			'trakt.disconnectConfirmBody' => 'Pleya will stop sending events to Trakt. You can reconnect any time.',
			'trakt.disconnectUnconfirmed' => 'Disconnected in Pleya, but Trakt did not confirm it. If needed, remove Pleya in your Trakt settings.',
			'trakt.scrobble' => 'Real-time scrobbling',
			'trakt.scrobbleDescription' => 'Send play, pause, and stop events to Trakt during playback.',
			'trakt.watchedSync' => 'Sync watched status',
			'trakt.watchedSyncDescription' => 'When you mark items watched in Pleya, mark them on Trakt.',
			'trakt.sendTitle' => 'Send your watching to Trakt?',
			'trakt.sendBody' => 'Pleya sends play events and watched marks to Trakt only if you allow it. You can change this later under Trakt in Settings.',
			'trakt.sendAllow' => 'Allow',
			'trakt.sendDecline' => 'Not now',
			'trackers.title' => 'Trackers',
			'trackers.hubSubtitle' => 'Sync watch progress with Trakt and other services.',
			'trackers.notConnected' => 'Not connected',
			'trackers.connectedAs' => ({required Object username}) => 'Connected as @${username}',
			'trackers.scrobble' => 'Track progress automatically',
			'trackers.scrobbleDescription' => 'Update your list when you finish an episode or movie.',
			'trackers.disconnectConfirm' => ({required Object service}) => 'Disconnect ${service}?',
			'trackers.disconnectConfirmBody' => ({required Object service}) => 'Pleya will stop updating ${service}. Reconnect any time.',
			'trackers.connectFailed' => ({required Object service}) => 'Couldn\'t connect to ${service}. Try again.',
			'trackers.services.mal' => 'MyAnimeList',
			'trackers.services.anilist' => 'AniList',
			'trackers.services.simkl' => 'Simkl',
			'trackers.deviceCode.title' => ({required Object service}) => 'Activate Pleya on ${service}',
			'trackers.deviceCode.body' => ({required Object url}) => 'Visit ${url} and enter this code:',
			'trackers.deviceCode.openToActivate' => ({required Object service}) => 'Open ${service} to activate',
			'trackers.deviceCode.waitingForAuthorization' => 'Waiting for authorization…',
			'trackers.deviceCode.codeCopied' => 'Code copied',
			'trackers.oauthProxy.title' => ({required Object service}) => 'Sign in to ${service}',
			'trackers.oauthProxy.body' => 'Scan this QR code or open the URL on any device.',
			'trackers.oauthProxy.openToSignIn' => ({required Object service}) => 'Open ${service} to sign in',
			'trackers.oauthProxy.urlCopied' => 'URL copied',
			'trackers.libraryFilter.title' => 'Library filter',
			'trackers.libraryFilter.subtitleAllSyncing' => 'Syncing all libraries',
			'trackers.libraryFilter.subtitleNoneSyncing' => 'Nothing syncing',
			'trackers.libraryFilter.subtitleBlocked' => ({required Object count}) => '${count} blocked',
			'trackers.libraryFilter.subtitleAllowed' => ({required Object count}) => '${count} allowed',
			'trackers.libraryFilter.mode' => 'Filter mode',
			'trackers.libraryFilter.modeBlacklist' => 'Blacklist',
			'trackers.libraryFilter.modeWhitelist' => 'Whitelist',
			'trackers.libraryFilter.modeHintBlacklist' => 'Sync every library except the ones checked below.',
			'trackers.libraryFilter.modeHintWhitelist' => 'Sync only the libraries checked below.',
			'trackers.libraryFilter.libraries' => 'Libraries',
			'trackers.libraryFilter.noLibraries' => 'No libraries available',
			'addServer.addJellyfinTitle' => 'Add Jellyfin server',
			'addServer.serverUrls' => 'Server URLs',
			'addServer.serverUrlsHelper' => 'Multiple URLs allowed, separated by commas.',
			'addServer.findServer' => 'Find server',
			'addServer.searchingLocalServers' => 'Looking for servers on your network...',
			'addServer.localServers' => 'Servers on your network',
			'addServer.username' => 'Username',
			'addServer.password' => 'Password',
			'addServer.signIn' => 'Sign in',
			'addServer.change' => 'Change',
			'addServer.required' => 'Required',
			'addServer.couldNotReachServer' => 'Could not reach the server',
			'addServer.signInFailed' => 'Sign-in failed',
			'addServer.quickConnectFailed' => 'Quick Connect failed',
			'addServer.addPlexTitle' => 'Sign in with Plex',
			'addServer.pinExpired' => 'The code expired before sign-in. Please try again.',
			'addServer.duplicatePlexAccount' => 'Already signed in to Plex. Sign out to switch accounts.',
			'addServer.failedToRegisterAccount' => 'Failed to register account',
			'addServer.enterJellyfinUrlError' => 'Enter your Jellyfin server URL',
			'addServer.enterEmbyUrlError' => 'Enter your Emby server URL',
			'addServer.addConnectionTitle' => 'Add connection',
			'addServer.addConnectionTitleScoped' => ({required Object name}) => 'Add to ${name}',
			'addServer.signInWithPlexCard' => 'Sign in with Plex',
			'addServer.signInWithPlexCardSubtitle' => 'Authorize this device. Shared servers are added.',
			'addServer.signInWithPlexCardSubtitleScoped' => 'Authorize a Plex account. Home users become profiles.',
			'addServer.connectToJellyfinCard' => 'Connect to Jellyfin',
			'addServer.connectToJellyfinCardSubtitle' => 'Enter your server URL, username, and password.',
			'addServer.connectToJellyfinCardSubtitleScoped' => ({required Object name}) => 'Sign in to a Jellyfin server. Binds to ${name}.',
			'addServer.addEmbyTitle' => 'Add Emby server',
			'addServer.connectToEmbyCard' => 'Connect to Emby',
			'addServer.connectToEmbyCardSubtitleScoped' => ({required Object name}) => 'Sign in to an Emby server. Binds to ${name}.',
			'addServer.connectToPleyaServerCard' => 'Connect to Pleya Server',
			'addServer.connectToPleyaServerCardSubtitle' => 'Your own server. Enter its address to continue.',
			'addServer.connectToPleyaServerCardSubtitleScoped' => ({required Object name}) => 'Sign in to a Pleya Server. Binds to ${name}.',
			'addServer.addPleyaServerTitle' => 'Add Pleya Server',
			'addServer.enterPleyaServerUrlError' => 'Enter your Pleya Server address',
			'addServer.pleyaServerAddressLabel' => 'Server address',
			'addServer.pleyaServerAddressHint' => 'http://192.168.1.10:8832',
			'addServer.pleyaServerFindServer' => 'Continue',
			'addServer.pleyaServerChangeServer' => 'Change server',
			'addServer.pleyaServerSetupTitle' => 'First run',
			'addServer.pleyaServerSetupExplainer' => 'This server has no owner yet. The setup code is printed on its console at first start.',
			'addServer.pleyaServerSetupCodeLabel' => 'Setup code',
			'addServer.pleyaServerCreateOwner' => 'Create owner',
			'addServer.pleyaServerPasswordTooShort' => 'Choose a password of at least 8 characters',
			'addServer.pleyaServerNoPasswordMethod' => 'This server does not accept a password sign-in. Update Pleya to a version that speaks its method.',
			'addServer.pleyaServerNotFound' => 'No Pleya Server answers at this address',
			_ => null,
		} ?? switch (path) {
			'addServer.pleyaServerOtherVersion' => 'This server and this app do not understand each other\'s version. Update both and try again.',
			'addServer.pleyaServerOwnerExists' => 'This server already has an owner. You sign in with the details you just entered.',
			'addServer.pleyaServerWrongCredentials' => 'That username and password do not match',
			'addServer.pleyaServerSetupCodeInvalid' => 'That setup code is not valid or has expired',
			'addServer.pleyaServerTooManyAttempts' => 'Too many attempts. Wait a moment and try again.',
			'addServer.pleyaServerTooManyAttemptsWait' => ({required Object seconds}) => 'Too many attempts. Try again in ${seconds} s.',
			'addServer.pleyaServerConnected' => ({required Object name}) => 'Connected to ${name}',
			'addServer.borrowFromAnotherProfile' => 'Borrow from another profile',
			'addServer.borrowFromAnotherProfileSubtitle' => 'Reuse another profile\'s connection. PIN-protected profiles require a PIN.',
			'addLocalFolder.cardTitle' => 'Local Folder',
			'addLocalFolder.cardSubtitle' => 'Browse media files from a folder on your device',
			'addLocalFolder.title' => 'Add Local Folder',
			'addLocalFolder.description' => 'Select a folder on your device containing movies or TV shows. Pleya will scan the folder structure and list your media.',
			'addLocalFolder.libraryType' => 'Library type',
			'addLocalFolder.typeMovies' => 'Movies',
			'addLocalFolder.typeTvShows' => 'TV Shows',
			'addLocalFolder.typeMixed' => 'Mixed',
			'addLocalFolder.directory' => 'Directory',
			'addLocalFolder.chooseDirectory' => 'Choose a directory…',
			'addLocalFolder.nameLabel' => 'Display name',
			'addLocalFolder.nameHint' => 'e.g. My Movies',
			'addLocalFolder.save' => 'Add folder',
			'addLocalFolder.saveError' => 'Failed to add local folder',
			'addLocalFolder.entriesFound' => ({required Object count}) => '${count} items found in folder',
			'pleyaShare.cardTitle' => 'Pleya Share',
			'pleyaShare.cardSubtitle' => 'Connect to another Pleya device sharing its media',
			'pleyaShare.hostTitle' => 'Share my media',
			'pleyaShare.hostDescription' => 'Other Pleya devices on this network can browse, stream, and download your local folders. Keep this screen open while sharing.',
			'pleyaShare.hostDescriptionIos' => 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running while your device is locked.',
			'pleyaShare.howItWorksTitle' => 'How Pleya Share works',
			'pleyaShare.howItWorksBody' => 'One device is the server: it shares its local folders. Other Pleya devices pair once with the QR code or the 6-digit code and can then browse, stream, and download from it.\n\n• On newer devices (iOS 26+, most Android phones) devices also find each other directly via Wi-Fi Aware, with no hotspot or router at all.\n• Works over Wi-Fi, a personal hotspot, or a cable: ethernet adapters, or USB-C with USB tethering enabled on the host (Android, or iPhone to a computer). Direct iPhone-to-iPad over USB is not supported by iOS. No internet needed.\n• Paired devices reconnect automatically — pairing is needed only once.\n• Watch progress and artwork sync with your Plex or Jellyfin account when available.',
			'pleyaShare.hostToggle' => 'Share local folders',
			'pleyaShare.noLocalFolders' => 'Add a local folder first — there is nothing to share yet.',
			'pleyaShare.pairCodeLabel' => 'Pairing code',
			'pleyaShare.pairCodeHint' => 'Enter this code on the other device. The code changes after each successful pairing.',
			'pleyaShare.regenerateCode' => 'New code',
			'pleyaShare.pairedDevices' => 'Paired devices',
			'pleyaShare.noGuests' => 'No devices paired yet',
			'pleyaShare.revokeGuest' => 'Remove device',
			'pleyaShare.joinTitle' => 'Connect to Pleya Share',
			'pleyaShare.joinDescription' => 'Pick a host found on your network or enter its address, then type the 6-digit code shown on that device.',
			'pleyaShare.hostsFound' => 'Hosts on your network',
			'pleyaShare.searching' => 'Searching for hosts…',
			'pleyaShare.noHostsFound' => 'No hosts found. Make sure sharing is turned on and both devices are on the same network.',
			'pleyaShare.refresh' => 'Search again',
			'pleyaShare.manualHost' => 'Host address (IP)',
			'pleyaShare.codeLabel' => '6-digit code',
			'pleyaShare.scanQr' => 'Scan QR code',
			'pleyaShare.scanQrHint' => 'Point the camera at the QR code on the host device',
			'pleyaShare.cameraPermissionDenied' => 'Camera access is needed to scan the QR code.',
			'pleyaShare.connect' => 'Connect',
			'pleyaShare.pairFailed' => 'Pairing failed. Check the code and try again.',
			'pleyaShare.paired' => ({required Object name}) => 'Connected to ${name}',
			'pleyaShare.pairUnreachable' => 'Host not reachable. Check the address and network.',
			'pleyaShare.addFolder' => 'Add a local folder',
			'pleyaShare.notificationTitle' => 'Sharing media',
			'pleyaShare.notificationText' => 'Other Pleya devices can stream your local folders',
			'pleyaShare.hostDescriptionAndroid' => 'Other Pleya devices on this network can browse, stream, and download your local folders. Sharing keeps running in the background with a notification.',
			'pleyaShare.scanningSubnet' => 'Scanning the network…',
			'sourcePicker.playTitle' => 'Choose where to play',
			'sourcePicker.detailsTitle' => 'Choose a source for the details',
			'sourcePicker.availableOnOneServer' => 'Available on 1 server',
			'sourcePicker.availableOnManyServers' => ({required Object count}) => 'Available on ${count} servers',
			'sourcePicker.oneServerUnchecked' => '1 server could not be checked',
			'sourcePicker.manyServersUnchecked' => ({required Object count}) => '${count} servers could not be checked',
			'sourcePicker.checkingMoreSources' => 'Checking more sources…',
			'sourcePicker.lastUsed' => 'Last used',
			'sourcePicker.currentSource' => 'Current source',
			'sourcePicker.unavailable' => 'Not available',
			'sourcePicker.signInRequired' => 'Sign in required',
			'sourcePicker.resumeAt' => ({required Object position}) => 'Resume at ${position}',
			'sourcePicker.watched' => 'Watched',
			'sourcePicker.noneReachableTitle' => 'No source is currently reachable.',
			'sourcePicker.reauthRequiredTitle' => 'Sign in again to reach this title.',
			'sourcePicker.manageServers' => 'Manage servers',
			'sourcePicker.source' => 'Source',
			'sourcePicker.sourceLabel' => ({required Object source}) => 'Source: ${source}',
			'sourcePicker.change' => 'Change',
			'sourcePicker.playbackFailedTitle' => 'This source could not be played.',
			'sourcePicker.detailLoadFailedTitle' => 'This title could not be loaded.',
			'sourcePicker.chooseAnotherSource' => 'Choose another source',
			'sourcePicker.rowSemantics' => ({required Object index, required Object count, required Object description}) => 'Source ${index} of ${count}: ${description}',
			'sourcePicker.preferredServer' => 'Preferred server',
			'sourcePicker.setPreferredServer' => ({required Object server}) => 'Always use ${server}',
			'sourcePicker.playOnServer' => ({required Object server}) => 'Play on ${server}',
			'unifiedCatalog.moviesTitle' => 'Movies',
			'unifiedCatalog.seriesTitle' => 'Series',
			'unifiedCatalog.sources' => ({required Object count}) => '${count} sources',
			'unifiedCatalog.allSources' => 'All sources',
			'unifiedCatalog.oneSource' => '1 source',
			'unifiedCatalog.seasons' => ({required Object count}) => '${count} seasons',
			'unifiedCatalog.oneSeason' => '1 season',
			'unifiedCatalog.titleCount' => ({required Object count}) => '${count} titles',
			'unifiedCatalog.oneTitle' => '1 title',
			'unifiedCatalog.titlesLoaded' => ({required Object count}) => '${count} titles loaded',
			'unifiedCatalog.jumpTo' => 'Jump to',
			'unifiedCatalog.loadMore' => 'Load more',
			'unifiedCatalog.loadingMore' => 'Loading more…',
			'unifiedCatalog.sort.title' => 'Sort',
			'unifiedCatalog.sort.titleAsc' => 'Title A–Z',
			'unifiedCatalog.sort.titleDesc' => 'Title Z–A',
			'unifiedCatalog.sort.recentlyAdded' => 'Recently added',
			'unifiedCatalog.sort.oldestAdded' => 'Oldest added',
			'unifiedCatalog.sort.latestEpisode' => 'Latest episode',
			'unifiedCatalog.sort.newestRelease' => 'Newest release',
			'unifiedCatalog.sort.oldestRelease' => 'Oldest release',
			'unifiedCatalog.sort.yearNewest' => 'Newest year',
			'unifiedCatalog.sort.yearOldest' => 'Oldest year',
			'unifiedCatalog.sort.recentlyWatched' => 'Recently watched',
			'unifiedCatalog.sort.fields.title' => 'Title',
			'unifiedCatalog.sort.fields.year' => 'Year',
			'unifiedCatalog.sort.fields.releaseDate' => 'Release date',
			'unifiedCatalog.sort.fields.criticRating' => 'Critics',
			'unifiedCatalog.sort.fields.audienceRating' => 'Audience',
			'unifiedCatalog.sort.fields.userRating' => 'Rating',
			'unifiedCatalog.sort.fields.contentRating' => 'Age rating',
			'unifiedCatalog.sort.fields.duration' => 'Duration',
			'unifiedCatalog.sort.fields.progress' => 'Progress',
			'unifiedCatalog.sort.fields.plays' => 'Plays',
			'unifiedCatalog.sort.fields.addedAt' => 'Added',
			'unifiedCatalog.sort.fields.lastContentAdded' => 'Latest episode',
			'unifiedCatalog.sort.fields.recentlyWatched' => 'Watched',
			'unifiedCatalog.sort.fields.resolution' => 'Resolution',
			'unifiedCatalog.sort.pageTitle' => 'Sort by',
			'unifiedCatalog.rail.sources' => 'Sources',
			'unifiedCatalog.rail.noFilters' => 'None',
			'unifiedCatalog.rail.filtersActive' => ({required Object count}) => '${count} active',
			'unifiedCatalog.filters.title' => 'Filters',
			'unifiedCatalog.filters.activeCount' => ({required Object count}) => '${count} active',
			'unifiedCatalog.filters.status' => 'Status',
			'unifiedCatalog.filters.genre' => 'Genre',
			'unifiedCatalog.filters.year' => 'Year',
			'unifiedCatalog.filters.contentRating' => 'Age rating',
			'unifiedCatalog.filters.servers' => 'Servers',
			'unifiedCatalog.filters.libraries' => 'Libraries',
			'unifiedCatalog.filters.apply' => 'Apply',
			'unifiedCatalog.filters.clearAll' => 'Clear all',
			'unifiedCatalog.filters.all' => 'All',
			'unifiedCatalog.filters.unwatched' => 'Unwatched',
			'unifiedCatalog.filters.inProgress' => 'In progress',
			'unifiedCatalog.filters.watched' => 'Watched',
			'unifiedCatalog.filters.unsupported' => 'Not available for the current sources',
			'unifiedCatalog.filters.someUnavailable' => 'Some filters are unavailable for the selected sources',
			'unifiedCatalog.filters.noValues' => 'Nothing to choose from',
			'unifiedCatalog.filters.decade' => 'Decade',
			'unifiedCatalog.filters.quick.all' => 'All',
			'unifiedCatalog.filters.quick.hdr' => 'HDR',
			'unifiedCatalog.filters.quick.dolbyVision' => 'Dolby Vision',
			'unifiedCatalog.filters.quick.hdr10Plus' => 'HDR10+',
			'unifiedCatalog.filters.quick.atmos' => 'Atmos',
			'unifiedCatalog.filters.quick.unwatched' => 'Unwatched',
			'unifiedCatalog.filters.quick.inProgress' => 'In progress',
			'unifiedCatalog.filters.quick.unmatched' => 'Unmatched',
			'unifiedCatalog.filters.quick.duplicates' => 'Duplicates',
			'unifiedCatalog.filters.quick.watched' => 'Watched',
			'unifiedCatalog.filters.pageTitle' => 'Filter by',
			'unifiedCatalog.states.emptyTitle' => 'This catalog is empty',
			'unifiedCatalog.states.emptyBody' => 'No visible library holds anything for this page.',
			'unifiedCatalog.states.filterEmptyTitle' => 'Nothing matches these filters',
			'unifiedCatalog.states.filterEmptyBody' => 'Clear a filter to see more titles.',
			'unifiedCatalog.states.clearFilters' => 'Clear filters',
			'unifiedCatalog.states.errorTitle' => 'The catalog could not be loaded',
			'unifiedCatalog.states.errorBody' => 'No server answered. Check your connection and try again.',
			'unifiedCatalog.states.partialOne' => '1 library did not answer',
			'unifiedCatalog.states.partialMany' => ({required Object count}) => '${count} libraries did not answer',
			'unifiedCatalog.semantics.watched' => 'Watched',
			'unifiedCatalog.semantics.inProgress' => 'In progress',
			'unifiedCatalog.semantics.loadingMore' => 'Loading more titles',
			'unifiedCatalog.discovery.allMovies' => 'All movies',
			'unifiedCatalog.discovery.allSeries' => 'All series',
			'unifiedCatalog.discovery.episodeLabel' => ({required Object season, required Object episode}) => 'S${season} E${episode}',
			'unifiedCatalog.discovery.partial' => 'Some sources did not answer',
			'unifiedCatalog.discovery.emptyTitle' => 'Nothing to discover yet',
			'unifiedCatalog.discovery.emptyBody' => 'No visible library has anything to show here.',
			'unifiedCatalog.discovery.semantics.section' => ({required Object title, required Object count}) => '${title}, ${count} titles',
			'unifiedCatalog.discovery.semantics.position' => ({required Object position, required Object count}) => '${position} of ${count}',
			'unifiedCatalog.discovery.semantics.viewAllMovies' => 'View all movies, opens the complete catalog',
			'unifiedCatalog.discovery.semantics.viewAllSeries' => 'View all series, opens the complete catalog',
			'unifiedCatalog.home.featured' => 'Featured',
			'unifiedCatalog.homeRows.customize' => 'Customise Home',
			'unifiedCatalog.homeRows.customizeSubtitle' => 'Move or hide rows, or build one from a filter',
			'unifiedCatalog.homeRows.customizeIntro' => 'Move, hide or edit your rows. Featured and Continue Watching stay where they are.',
			'unifiedCatalog.homeRows.featured' => 'Featured',
			'unifiedCatalog.homeRows.alwaysFirst' => 'Always at the top',
			'unifiedCatalog.homeRows.alwaysSecond' => 'Always second',
			'unifiedCatalog.homeRows.fixed' => 'fixed',
			'unifiedCatalog.homeRows.done' => 'Done',
			'unifiedCatalog.homeRows.moveUp' => 'Move up',
			'unifiedCatalog.homeRows.moveDown' => 'Move down',
			'unifiedCatalog.homeRows.hide' => 'Hide',
			'unifiedCatalog.homeRows.show' => 'Show',
			'unifiedCatalog.homeRows.edit' => 'Edit',
			'unifiedCatalog.homeRows.remove' => 'Remove',
			'unifiedCatalog.homeRows.hiddenNote' => 'hidden',
			'unifiedCatalog.homeRows.emptyNote' => 'empty',
			'unifiedCatalog.homeRows.shortRow' => 'short row',
			'unifiedCatalog.homeRows.ownRow' => 'Own row',
			'unifiedCatalog.homeRows.pleyaRow' => 'Pleya row',
			'unifiedCatalog.homeRows.newRow' => 'New row',
			'unifiedCatalog.homeRows.newRowSubtitle' => 'From a filter on films or series',
			'unifiedCatalog.homeRows.allInCatalog' => ({required Object count, required Object catalog}) => 'All ${count}, in ${catalog}',
			'unifiedCatalog.homeRows.wizardTitle' => 'New row',
			'unifiedCatalog.homeRows.wizardEditTitle' => 'Edit row',
			'unifiedCatalog.homeRows.stepName' => 'Name and type',
			'unifiedCatalog.homeRows.stepFilters' => 'Filters',
			'unifiedCatalog.homeRows.stepPreview' => 'Preview',
			'unifiedCatalog.homeRows.stepNameBody' => 'A row shows the films or series that match a filter.',
			'unifiedCatalog.homeRows.stepFiltersBody' => 'The same choices as in the full catalogue. Every line opens its own list.',
			'unifiedCatalog.homeRows.stepPreviewBody' => 'This is how the row will look on Home.',
			'unifiedCatalog.homeRows.kind' => 'Type',
			'unifiedCatalog.homeRows.name' => 'Name',
			'unifiedCatalog.homeRows.nameHint' => 'Leave empty and the name follows the filter, and keeps following it.',
			'unifiedCatalog.homeRows.status' => 'Status',
			'unifiedCatalog.homeRows.genre' => 'Genre',
			'unifiedCatalog.homeRows.year' => 'Year',
			'unifiedCatalog.homeRows.sources' => 'Sources',
			'unifiedCatalog.homeRows.sorting' => 'Sorting',
			'unifiedCatalog.homeRows.allYears' => 'All years',
			'unifiedCatalog.homeRows.next' => 'Next',
			'unifiedCatalog.homeRows.back' => 'Back',
			'unifiedCatalog.homeRows.addRow' => 'Add row',
			'unifiedCatalog.homeRows.saveRow' => 'Save row',
			'unifiedCatalog.homeRows.adjustFilters' => 'Adjust filters',
			'unifiedCatalog.homeRows.landsBelowContinue' => 'Lands directly under Continue Watching. You can move it afterwards in Customise Home.',
			'unifiedCatalog.homeRows.emptyPreviewTitle' => 'Nothing matches this filter',
			'unifiedCatalog.homeRows.emptyPreviewBody' => 'Widen the filter, or pick a different sort.',
			'unifiedCatalog.homeRows.morePosters' => ({required Object count}) => '+${count}',
			'unifiedCatalog.homeRows.dragIntro' => 'Drag the handle to move a row. Featured and Continue Watching stay where they are.',
			'unifiedCatalog.homeRows.dragIntroTablet' => 'Drag the handle to move a row. Tap one of your own rows to edit it.',
			'unifiedCatalog.homeRows.dragIntroDesktop' => 'Drag a row with the mouse to its new place. Featured and Continue Watching stay where they are.',
			'unifiedCatalog.homeRows.sectionFixed' => 'Fixed',
			'unifiedCatalog.homeRows.sectionYours' => 'Your rows',
			'unifiedCatalog.homeRows.onHomeCount' => ({required Object shown, required Object total}) => '${shown} of ${total} on Home',
			'unifiedCatalog.homeRows.titlesCount' => ({required Object count}) => '${count} titles',
			'unifiedCatalog.homeRows.sourcesCount' => ({required Object count}) => '${count} sources',
			'unifiedCatalog.homeRows.optInNote' => 'off by default',
			'unifiedCatalog.homeRows.onlyPlex' => 'Plex only',
			'unifiedCatalog.homeRows.hideOnHome' => 'Hide on Home',
			'unifiedCatalog.homeRows.showOnHome' => 'Show on Home',
			'unifiedCatalog.homeRows.allInCatalogMenu' => ({required Object catalog}) => 'All in ${catalog}',
			'unifiedCatalog.homeRows.moreActions' => 'More actions',
			'unifiedCatalog.homeRows.dragHandle' => 'Move',
			'unifiedCatalog.homeRows.rowPosition' => ({required Object position, required Object total}) => 'Row ${position} of ${total}',
			'unifiedCatalog.homeRows.removeTitle' => 'Delete this row?',
			'unifiedCatalog.homeRows.removeBody' => ({required Object name}) => '${name} disappears from Home. The titles themselves stay. This cannot be undone.',
			'unifiedCatalog.homeRows.stepOf' => ({required Object step}) => 'Step ${step} of 3',
			'unifiedCatalog.homeRows.close' => 'Close',
			'unifiedCatalog.homeRows.editRowTitle' => ({required Object name}) => 'Edit ${name}',
			'unifiedCatalog.homeRows.pickRowToEdit' => 'Tap one of your own rows to edit it, or make a new one.',
			'unifiedCatalog.onePlay' => '1 play',
			'unifiedCatalog.plays' => ({required Object count}) => '${count} plays',
			'tvNavigation.activeDestination' => 'current section',
			'tvNavigation.attentionRequired' => 'needs attention',
			'tvMyPleya.groupContent' => 'My content',
			'tvMyPleya.groupSources' => 'Libraries and sources',
			'tvMyPleya.groupPleya' => 'Pleya',
			'tvMyPleya.serversOnline' => ({required Object online, required Object total}) => '${online} of ${total} servers online',
			'tvMyPleya.noServers' => 'No servers connected',
			'tvMyPleya.statusOnline' => 'Online',
			'tvMyPleya.servers' => 'Servers',
			'tvMyPleya.activity' => 'Activity',
			'tvMyPleya.logs' => 'Logs',
			'tvMyPleya.watchlistSubtitle' => 'Saved films and series',
			'tvMyPleya.requestsSubtitle' => 'Requests and discovery',
			'tvMyPleya.downloadsSubtitle' => 'Offline and sync rules',
			'tvMyPleya.librariesSubtitle' => 'Media, collections, playlists',
			'tvMyPleya.libraryManagementSubtitle' => 'Manage media libraries',
			'tvMyPleya.collectionsSubtitle' => 'Browse collections across libraries',
			'tvMyPleya.playlistsSubtitle' => 'Playlists from connected servers',
			'tvMyPleya.serversSubtitle' => 'Connections and local sources',
			'tvMyPleya.activitySubtitle' => 'Now watching',
			'tvMyPleya.watchTogetherSubtitle' => 'Watch in sync with friends',
			'tvMyPleya.settingsSubtitle' => 'Display, player, trackers',
			'tvMyPleya.logsSubtitle' => 'Log files and crash reporting',
			'tvMyPleya.aboutSubtitle' => 'Version and licences',
			'tvMyPleya.logoutSubtitle' => 'Sign out on this device',
			'tvMyPleya.semantics.tile' => ({required Object title, required Object subtitle}) => '${title}. ${subtitle}',
			'tvMyPleya.semantics.tileWithCount' => ({required Object title, required Object subtitle, required Object count}) => '${title}. ${subtitle}. ${count}',
			'tvMyPleya.libraryCount' => ({required Object count}) => '${count} libraries',
			'tvMyPleya.eyebrow' => 'Your personal space',
			'tvMyPleya.heading' => ({required Object name}) => 'Your world, ${name}.',
			'tvMyPleya.headingNoName' => 'Your world.',
			'tvMyPleya.subline' => 'Keep what you love. Find it again without effort.',
			'tvMyPleya.bigPEyebrow' => 'Big P · your assistant',
			'tvMyPleya.bigPTitle' => 'What do you want to watch?',
			'tvMyPleya.bigPSubtitle' => 'Ask, discover and find something good faster.',
			'tvMyPleya.bigPAction' => 'Ask Big P',
			'tvMyPleya.quickLinks' => 'Quick links',
			'tvAccountMenu.title' => 'Profile',
			'tvAccountMenu.signedInAs' => ({required Object name}) => 'Signed in as ${name}',
			'tvAccountMenu.switchProfile' => 'Switch profile',
			'tvAccountMenu.switchProfileSubtitle' => 'Choose another profile',
			'tvAccountMenu.logout' => 'Sign out',
			'tvAccountMenu.logoutSubtitle' => 'Confirm before you sign out',
			'tvOfflineHome.title' => 'No server reachable',
			'tvOfflineHome.body' => 'None of your servers are answering right now. Reconnect once one is back online — My Pleya and Settings stay reachable while you wait.',
			'tvOfflineHome.manageServers' => 'Manage servers',
			'tvContextMenu.title' => 'Actions',
			'tvContextMenu.menuSemantics' => ({required Object index, required Object count, required Object label}) => 'Action ${index} of ${count}: ${label}',
			'tvContextMenu.noUsableSource' => 'No source is currently reachable, so this cannot be changed right now.',
			'tvContextMenu.doneOnAll' => ({required Object count}) => 'Done on all ${count} sources',
			'tvContextMenu.doneOnSome' => ({required Object done, required Object total}) => 'Done on ${done} of ${total} sources. The rest will be retried when they are back online.',
			'tvContextMenu.doneOnSomeNoRetry' => ({required Object done, required Object total}) => 'Done on ${done} of ${total} sources.',
			'tvContextMenu.failed' => 'That did not work',
			'tvContextMenu.moreInfo' => 'More Info',
			'tvContextMenu.changeSource' => 'Change Source',
			'languageSettings.title' => 'Language & subtitles',
			'languageSettings.description' => 'Audio and subtitle languages, and the series that keep their own',
			'languageSettings.globalHeader' => 'Global preference',
			'languageSettings.globalOwner' => ({required Object name}) => 'Pleya profile ${name} · applies to everything without a series preference of its own',
			'languageSettings.globalOwnerNoProfile' => 'Pleya profile · applies to everything without a series preference of its own',
			'languageSettings.audio' => 'Audio',
			'languageSettings.audioFallbackNote' => 'Without that language, the file\'s own default track',
			'languageSettings.subtitles' => 'Subtitles',
			'languageSettings.subtitlesNote' => 'Preferred language for everything',
			'languageSettings.subtitleFallback' => 'Subtitle fallback language',
			'languageSettings.subtitleFallbackNote' => 'Used when your preferred language is missing. Missing as well, and subtitles go off',
			'languageSettings.subtitleDisplay' => 'Show subtitles',
			'languageSettings.subtitleDisplayNote' => 'When subtitles come on by themselves',
			'languageSettings.subtitleDisplayForeign' => 'With foreign audio',
			'languageSettings.subtitleDisplayAlways' => 'Always',
			'languageSettings.subtitleDisplayNever' => 'Never automatically',
			'languageSettings.originalLanguage' => 'Original language',
			'languageSettings.noPreference' => 'No preference',
			'languageSettings.off' => 'off',
			'languageSettings.global' => 'global',
			'languageSettings.forced' => 'forced',
			'languageSettings.rememberHeader' => 'Remembering',
			'languageSettings.seriesHeader' => 'Series preferences',
			'languageSettings.seriesCount' => ({required Object count}) => '${count} series · they appear by themselves when you pick another language during a series',
			'languageSettings.seriesEmpty' => 'Series preferences appear by themselves when you pick another language during a series.',
			'languageSettings.seriesFootnote' => 'Select a series to see its preference or to put it back to the global one. An episode that is missing the language changes nothing here.',
			'languageSettings.seriesFull' => 'This list is full, for all profiles together. A new choice drops the oldest one.',
			'languageSettings.rowLanguages' => ({required Object audio, required Object subtitles}) => 'Audio: ${audio} · Subtitles: ${subtitles}',
			'languageSettings.rowOrigin' => ({required Object date, required Object episode, required Object device}) => 'Chosen on ${date} at ${episode} · ${device}',
			'languageSettings.rowOriginNoEpisode' => ({required Object date, required Object device}) => 'Chosen on ${date} · ${device}',
			'languageSettings.rowOriginNoDevice' => ({required Object date}) => 'Chosen on ${date}',
			'languageSettings.sheetOriginEpisode' => ({required Object date, required Object episode, required Object device}) => 'Series preference, chosen on ${date} at ${episode} on ${device}.',
			'languageSettings.sheetOrigin' => ({required Object date}) => 'Series preference, chosen on ${date}.',
			'languageSettings.sheetScopeLogical' => 'Applies wherever Pleya recognises this series as the same one.',
			'languageSettings.sheetScopeServer' => 'Applies on the source it was chosen on.',
			'languageSettings.sheetProfileValue' => ({required Object value}) => 'Pleya profile: ${value}',
			'languageSettings.useGlobal' => 'Use global preference',
			'languageSettings.useGlobalNote' => 'clears this series preference',
			'languageSettings.sheetFooter' => 'You pick a different language while watching, in the info panel.',
			'languageSettings.toastRemembered' => ({required Object kind, required Object language, required Object title}) => '${kind}: ${language} · remembered for ${title}',
			'languageSettings.toastRememberedDetail' => ({required Object global}) => 'The next episodes start this way. Your global preference stays ${global}.',
			'languageSettings.toastRememberedDetailNoGlobal' => 'The next episodes start this way.',
			'languageSettings.toastSessionOnly' => ({required Object kind, required Object language}) => '${kind}: ${language} · this playback only',
			'languageSettings.toastSessionOnlyDetail' => ({required Object title}) => 'Remembering per series is off, so nothing was stored for ${title}.',
			'languageSettings.toastFallback' => ({required Object wanted, required Object kind, required Object actual}) => 'No ${wanted} ${kind} in this episode · now ${actual}',
			'languageSettings.toastFallbackOff' => ({required Object wanted}) => 'No ${wanted} subtitles in this episode · subtitles off',
			'languageSettings.toastFallbackDetailSeries' => ({required Object title, required Object wanted}) => 'Your preference for ${title} stays ${wanted} and applies again as soon as an episode has it.',
			'languageSettings.toastFallbackDetailGlobal' => ({required Object wanted}) => 'Your global preference stays ${wanted} and applies again as soon as an episode has it.',
			'languageSettings.kindAudio' => 'Audio',
			'languageSettings.kindSubtitles' => 'Subtitles',
			'assistant.household.title' => 'Children at home',
			'assistant.household.tileNone' => 'No children entered yet',
			'assistant.household.tileCount' => ({required Object n}) => '${n} children',
			'assistant.household.tileOne' => '1 child',
			'assistant.household.section' => 'Children',
			'assistant.household.count' => ({required Object n}) => '${n} children',
			'assistant.household.countOne' => '1 child',
			'assistant.household.add' => 'Add child',
			'assistant.household.edit' => 'Edit child',
			'assistant.household.note' => 'On this device only. Big P uses this to filter suggestions for your children, on every profile. Names never go to the AI model, only the age of the youngest child.',
			'assistant.household.emptyTitle' => 'No children yet',
			'assistant.household.name' => 'Name',
			'assistant.household.birth' => 'Birth month',
			'assistant.household.month' => 'Month',
			'assistant.household.year' => 'Year',
			'assistant.household.ageYears' => ({required Object n}) => '${n} years',
			'assistant.household.ageMonths' => ({required Object n}) => '${n} months',
			'assistant.household.ageNewborn' => 'Newborn',
			'assistant.household.ageIgnored' => 'No longer counted',
			'assistant.household.preview' => ({required Object age}) => 'Now ${age}',
			'assistant.household.save' => 'Save',
			'assistant.household.delete' => 'Delete',
			'assistant.household.deleteTitle' => ({required Object name}) => 'Delete ${name}?',
			'assistant.household.deleteBody' => 'Big P will no longer filter for this child.',
			'assistant.household.deleteLast' => 'Big P will ask for the children again when you ask about your children.',
			'assistant.household.limit' => 'At most 8 children.',
			'assistant.household.tvHint' => 'Up and down chooses. Right goes to the year, OK to Save.',
			'assistant.household.cardTitle' => 'Which children?',
			'assistant.household.cardBody' => 'Add them once. Big P then filters with this on every profile. Names and months stay on this device. The AI model only gets the age of the youngest child.',
			'assistant.household.cardFull' => 'There are already 8 children at home. Change them under Settings > Big P > Children at home.',
			'assistant.household.addAnother' => 'Add another child',
			'assistant.household.saveAndSearch' => 'Save and keep searching',
			'assistant.household.months.0' => 'January',
			'assistant.household.months.1' => 'February',
			'assistant.household.months.2' => 'March',
			'assistant.household.months.3' => 'April',
			'assistant.household.months.4' => 'May',
			'assistant.household.months.5' => 'June',
			'assistant.household.months.6' => 'July',
			'assistant.household.months.7' => 'August',
			'assistant.household.months.8' => 'September',
			'assistant.household.months.9' => 'October',
			'assistant.household.months.10' => 'November',
			'assistant.household.months.11' => 'December',
			'assistant.kids.agesFirst' => 'First I need to know how old the children are.',
			'assistant.kids.householdFirst' => 'I do not know yet which children you mean or how old they are, so I show no titles.',
			'assistant.kids.noFit' => 'I have no title that suits the children\'s ages. Ask me another way.',
			'assistant.kids.header' => 'Pleya asks',
			'assistant.kids.title' => 'How old are the children?',
			'assistant.kids.body' => 'So I can keep the titles suitable. This stays on this device and with this profile only.',
			'assistant.kids.age' => ({required Object age}) => '${age} years',
			'assistant.kids.save' => 'Save and keep looking',
			'assistant.memory.stored' => ({required Object value}) => 'Remembered: ${value}.',
			'assistant.memory.replaced' => ({required Object value}) => 'Replaced with: ${value}.',
			'assistant.memory.forgotten' => ({required Object value}) => 'Forgotten: ${value}.',
			'assistant.memory.failed' => 'That did not work. Nothing was changed.',
			'assistant.memory.profileChanged' => 'This proposal belonged to another profile. Nothing was changed.',
			'assistant.memory.off' => 'The memory is off. Nothing was changed.',
			'assistant.memory.changed' => 'This memory was edited in the meantime. Nothing was changed.',
			'assistant.memory.kids' => 'This is now a children\'s profile. Big P uses no memory there; nothing was changed.',
			'assistant.memory.storyAsk' => 'Remembering and a story question do not go in one message. Do you want me to remember this?',
			'assistant.memory.storyOnly' => 'Remembering and a story question do not go in one message. Ask them one at a time.',
			'assistant.memory.refusedAges' => 'I do not keep children\'s ages here. Set them under Children\'s profile.',
			'assistant.memory.refusedLanguage' => 'I do not keep a language preference here. Set it in the language settings, under Language & subtitles.',
			'assistant.memory.refusedTooLong' => ({required Object max}) => 'That is too long to remember. A memory is one sentence of at most ${max} characters.',
			'assistant.memory.refusedFull' => 'The memory is full. Remove a memory first, then I can remember this.',
			'assistant.memory.notStored' => 'I did not remember that. Nothing was stored.',
			'assistant.memory.alreadyStored' => 'That was already in your memory.',
			'assistant.memory.view' => 'View memory',
			'assistant.memory.card.rememberTitle' => 'Shall I remember this?',
			'assistant.memory.card.replaceTitle' => 'Shall I replace this?',
			'assistant.memory.card.forgetTitle' => 'Shall I forget this?',
			'assistant.memory.card.memory' => 'Memory',
			'assistant.memory.card.category' => 'Category',
			'assistant.memory.card.disappears' => 'Goes away',
			'assistant.memory.card.fresh' => 'New',
			'assistant.memory.card.remember' => 'Remember',
			'assistant.memory.card.notRemember' => 'Don\'t remember',
			'assistant.memory.card.replace' => 'Replace',
			'assistant.memory.card.notReplace' => 'Don\'t replace',
			'assistant.memory.card.forget' => 'Forget',
			'assistant.memory.card.notForget' => 'Don\'t forget',
			'assistant.memory.categories.preference' => 'Preferences',
			'assistant.memory.categories.dislike' => 'Not for me',
			'assistant.memory.categories.household' => 'Household',
			'assistant.memory.categories.habit' => 'Viewing habits',
			'assistant.memory.categories.other' => 'Other',
			'assistant.memory.screen.title' => 'Memory',
			'assistant.memory.screen.tileSubtitle' => 'What Big P remembers about this profile',
			'assistant.memory.screen.status.updated' => 'Just updated',
			'assistant.memory.screen.status.updatedOn' => ({required Object date}) => 'Updated on ${date}',
			'assistant.memory.screen.status.writing' => 'Updating',
			'assistant.memory.screen.status.off' => 'Off',
			'assistant.memory.screen.status.empty' => 'Still empty',
			'assistant.memory.screen.status.waiting' => 'Waiting for your choice',
			'assistant.memory.screen.status.list' => 'List of memories',
			'assistant.memory.screen.status.kids' => 'Children\'s profile',
			'assistant.memory.screen.status.error' => 'Not available',
			'assistant.memory.screen.status.asking' => 'Big P is thinking',
			'assistant.memory.screen.sections.overview' => 'Overview',
			'assistant.memory.screen.sections.preference' => 'Preferences',
			'assistant.memory.screen.sections.dislike' => 'Not for you',
			'assistant.memory.screen.sections.household' => 'Household',
			'assistant.memory.screen.sections.habit' => 'Viewing habits',
			'assistant.memory.screen.sections.other' => 'Other',
			'assistant.memory.screen.deeper' => 'Dig deeper',
			'assistant.memory.screen.footer' => ({required Object n}) => 'Big P wrote this overview from ${n} memories.',
			'assistant.memory.screen.footerOne' => 'Big P wrote this overview from 1 memory.',
			'assistant.memory.screen.footerPartial' => ({required Object n, required Object m}) => 'Big P wrote this overview from ${n} of your ${m} memories.',
			'assistant.memory.screen.footerManageMenu' => 'You manage the memories themselves from the menu.',
			'assistant.memory.screen.footerManageList' => 'You manage the memories themselves under Manage memories.',
			'assistant.memory.screen.kidsAgesLine' => 'Children\'s ages are kept under Children\'s profile.',
			'assistant.memory.screen.fallbackNote' => 'Big P could not write the overview right now. These are your memories.',
			'assistant.memory.screen.ask' => 'Ask or update',
			'assistant.memory.screen.askTvHint' => 'Opens the keyboard or dictation',
			'assistant.memory.screen.send' => 'Send',
			'assistant.memory.screen.dismissAnswer' => 'Close answer',
			'assistant.memory.screen.needsSetup' => 'Set up a model first under Settings, Big P.',
			'assistant.memory.screen.askFailed' => 'Big P could not answer right now. Try again later.',
			'assistant.memory.screen.menu.open' => 'Menu',
			'assistant.memory.screen.menu.title' => 'Memory',
			'assistant.memory.screen.menu.management' => 'Manage',
			'assistant.memory.screen.menu.manage' => 'Manage memories',
			'assistant.memory.screen.menu.use' => 'Use memory',
			'assistant.memory.screen.menu.useOn' => 'Use memory: On',
			'assistant.memory.screen.menu.useOff' => 'Use memory: Off',
			'assistant.memory.screen.menu.useNote' => 'Big P remembers what you ask him to remember, for this profile. Memories stay on this device unless you explicitly connect them to your own Pleya Server account. With a cloud model, relevant memories go along with your question, and this profile\'s memories for the overview.',
			'assistant.memory.screen.menu.rewrite' => 'Write overview again',
			'assistant.memory.screen.menu.clear' => 'Clear all memories',
			'assistant.memory.screen.clearDialog.title' => 'Clear all memories?',
			'assistant.memory.screen.clearDialog.body' => 'Big P forgets everything he remembered about this profile. This cannot be undone.',
			'assistant.memory.screen.clearDialog.confirm' => 'Clear',
			'assistant.memory.screen.off.title' => 'Memory is off.',
			'assistant.memory.screen.off.body' => 'Big P remembers nothing and uses nothing. Existing memories are kept until you clear them.',
			'assistant.memory.screen.off.turnOn' => 'Turn memory on',
			'assistant.memory.screen.empty.title' => 'No memories yet.',
			'assistant.memory.screen.empty.body' => 'Tell Big P what he should know about you, for example: remember that I do not like horror.',
			'assistant.memory.screen.kids.title' => 'This is a children\'s profile.',
			'assistant.memory.screen.kids.body' => 'Big P uses no memory here. You can view and clear the memories.',
			'assistant.memory.screen.error.title' => 'The memories cannot be read.',
			'assistant.memory.screen.error.body' => 'Nothing was changed. Try again.',
			'assistant.memory.screen.list.title' => 'Memories',
			'assistant.memory.screen.list.profile' => ({required Object name}) => 'Profile ${name}',
			'assistant.memory.screen.list.search' => 'Search memories',
			'assistant.memory.screen.list.searchTv' => 'Search',
			'assistant.memory.screen.list.searchClear' => 'Clear search',
			'assistant.memory.screen.list.all' => 'All',
			'assistant.memory.screen.list.header' => 'Memories',
			'assistant.memory.screen.list.count' => ({required Object n}) => '${n} memories',
			'assistant.memory.screen.list.countOne' => '1 memory',
			'assistant.memory.screen.list.countOf' => ({required Object n, required Object m}) => '${n} of ${m} memories',
			'assistant.memory.screen.list.none' => 'No memories found.',
			'assistant.memory.screen.list.kidsHeader' => 'From your children\'s profile',
			'assistant.memory.screen.list.kidsAges' => 'Children\'s ages',
			'assistant.memory.screen.list.kidsAgesNote' => 'Managed under Children\'s profile',
			'assistant.memory.screen.list.and' => 'and',
			_ => null,
		} ?? switch (path) {
			'assistant.memory.screen.list.add' => 'Add memory',
			'assistant.memory.screen.sources.userExplicit' => 'Asked by you',
			'assistant.memory.screen.sources.assistantConfirmed' => 'Proposed by Big P, confirmed by you',
			'assistant.memory.screen.sources.settingsManual' => 'Added by you',
			'assistant.memory.screen.sheet.title' => 'Memory',
			'assistant.memory.screen.sheet.addTitle' => 'Add memory',
			'assistant.memory.screen.sheet.text' => 'Text',
			'assistant.memory.screen.sheet.hint' => 'For example: I do not like horror',
			'assistant.memory.screen.sheet.category' => 'Category',
			'assistant.memory.screen.sheet.source' => 'Origin',
			'assistant.memory.screen.sheet.created' => 'Added on',
			'assistant.memory.screen.sheet.updated' => 'Last changed',
			'assistant.memory.screen.sheet.privacy' => 'Do not store passwords or medical details.',
			'assistant.memory.screen.sheet.deleteTitle' => 'Delete memory?',
			'assistant.memory.screen.sheet.deleteBody' => 'Big P forgets this. This cannot be undone.',
			'assistant.memory.screen.sheet.readOnly' => 'On a children\'s profile you can view and clear memories, not change them.',
			'assistant.memory.screen.codes.exists' => 'This memory is already there.',
			'assistant.memory.screen.codes.duplicate' => 'Another memory already says this.',
			'assistant.memory.screen.codes.empty' => 'Type a sentence first.',
			'assistant.memory.screen.codes.tooLong' => ({required Object max}) => 'Too long. A memory is one sentence of at most ${max} characters.',
			'assistant.memory.screen.codes.notSingleLine' => 'A memory is one line.',
			'assistant.memory.screen.codes.controlCharacters' => 'This text holds characters that cannot be stored.',
			'assistant.memory.screen.codes.ownedKidsAges' => 'Children\'s ages belong under Children\'s profile, not in the memory.',
			'assistant.memory.screen.codes.ownedLanguage' => 'A language preference is set under Language & subtitles, not in the memory.',
			'assistant.memory.screen.codes.limitReached' => 'The memory is full. Remove a memory first.',
			'assistant.memory.screen.codes.notFound' => 'This memory no longer exists.',
			'assistant.memory.screen.codes.profileGone' => 'This profile was switched or removed. Nothing was changed.',
			'assistant.memory.screen.codes.storageFailed' => 'Saving did not work. Nothing was changed.',
			'assistant.memory.sync.title' => 'Sync via Pleya Server',
			'assistant.memory.sync.local' => 'Stored on this device',
			'assistant.memory.sync.syncing' => 'Syncing…',
			'assistant.memory.sync.pending' => 'Changes waiting to sync',
			'assistant.memory.sync.synced' => 'Changes confirmed by the server',
			'assistant.memory.sync.unavailable' => 'Server unavailable or account not permitted',
			'assistant.memory.sync.error' => 'Sync failed. Your local memories are retained.',
			'assistant.memory.sync.conflict' => 'Changes need your choice',
			'assistant.memory.sync.quarantine' => 'Server memory changed after a reset or restore. Review before using it.',
			'assistant.memory.sync.account' => 'Choose your own Pleya Server account',
			'assistant.memory.sync.noAccount' => 'No eligible Pleya Server account is connected. Sign in to an updated server with your own account.',
			'assistant.memory.sync.preview' => ({required Object account}) => 'Share these memories with ${account}',
			'assistant.memory.sync.previewNote' => 'Existing server memories are retained. Household memories stay on this device. Only selected memories will be shared.',
			'assistant.memory.sync.connect' => 'Confirm and sync',
			'assistant.memory.sync.refresh' => 'Sync now',
			'assistant.memory.sync.disconnect' => 'Disconnect',
			'assistant.memory.sync.disconnectNote' => 'Stop syncing this profile? Memories stay on this device and on the server.',
			'assistant.memory.sync.reviewReset' => 'Review restored memories',
			'assistant.memory.sync.acceptReset' => 'Use these server memories',
			'assistant.memory.sync.resetNote' => 'Confirm this server snapshot as the new basis. Old pending changes will not be uploaded automatically.',
			'assistant.memory.sync.localVersion' => 'This device',
			'assistant.memory.sync.serverVersion' => 'Server',
			'assistant.memory.sync.keepLocal' => 'Keep this version',
			'assistant.memory.sync.keepServer' => 'Use server version',
			'assistant.memory.sync.keepBoth' => 'Keep both',
			'assistant.memory.sync.deleted' => 'Removed',
			'assistant.memory.sync.select' => 'Share',
			'assistant.memory.sync.lastConfirmed' => ({required Object time}) => 'Last confirmed: ${time}',
			'assistant.memory.sync.importLimit' => ({required Object count}) => 'This would store ${count} memories on this device. The limit is 200; remove memories before connecting.',
			'assistant.memory.sync.clearChanged' => 'The server changed after you asked to erase memory. Review these facts and confirm erasing this server snapshot.',
			'assistant.memory.sync.clearServer' => 'Erase these server memories',
			'assistant.memory.sync.clearEverywhere' => 'Erase all memories for this profile and its linked Pleya Server account? Other connected devices receive the deletion when they reconnect.',
			'assistant.tileTitle' => 'Big P',
			'assistant.tileSubtitle' => 'Pleya Assistant',
			'assistant.providerLabel' => 'AI provider',
			'assistant.mobile.greeting' => ({required Object name}) => 'Hi ${name}, what are we looking for?',
			'assistant.mobile.noModelTitle' => 'I don\'t have a brain yet.',
			'assistant.mobile.noModelBody' => 'Pick a language model and I\'ll find movies, request titles and run your servers.',
			'assistant.mobile.setup' => 'Set up model',
			'assistant.mobile.icloudNote' => 'Your setting follows you to your iPad and Apple TV through iCloud Keychain.',
			'assistant.mobile.listening' => 'Listening…',
			'assistant.mobile.listeningHint' => 'Say your question, or type it.',
			'assistant.mobile.askFurther' => 'Ask more',
			'assistant.mobile.moreTitles' => ({required Object n}) => '${n} more titles',
			'assistant.mobile.searchAsk' => 'Ask Big P',
			'assistant.mobile.faceButton' => 'Summon Big P',
			'assistant.mobile.notConfirmedYet' => 'Choose first: confirm or cancel.',
			'assistant.mobile.newConversation' => 'New conversation',
			'assistant.mobile.newConversationShort' => 'New',
			'assistant.locked.badge' => 'Not available on this account',
			'assistant.locked.title' => 'Big P is not turned on for this account yet',
			'assistant.locked.body' => 'With Big P you ask Pleya to do admin tasks, such as scanning a library or creating a user. It is a Pleya feature that this account does not have yet.',
			'assistant.locked.note' => 'You cannot turn it on or buy it here. Once your account has access, this tile opens the question screen.',
			'assistant.locked.back' => 'Back to My Pleya',
			'assistant.setup.badge' => 'Not set up yet',
			'assistant.setup.title' => 'To use Big P, first set up an AI provider.',
			'assistant.setup.body' => 'Big P sends your question to a language model to understand what you mean. Pleya checks your rights, asks for confirmation on sensitive actions and carries them out itself.',
			'assistant.setup.action' => 'Set up Big P',
			'assistant.setup.back' => 'Back',
			'assistant.idle.greeting' => ({required Object name}) => 'Hi ${name}, what needs doing?',
			'assistant.idle.status' => ({required Object servers}) => 'Ready for your question · ${servers}',
			'assistant.idle.ask' => 'Ask Big P',
			'assistant.idle.examplesHeader' => 'For example',
			'assistant.examples.tonight.0' => 'What in my library can I watch tonight?',
			'assistant.examples.tonight.1' => 'Pick a comedy from my library for tonight.',
			'assistant.examples.tonight.2' => 'Find an exciting movie in my library for tonight.',
			'assistant.examples.startSeries.0' => 'Which series in my library can I start tonight?',
			'assistant.examples.forKids.0' => 'Do I have something for the kids?',
			'assistant.examples.unwatched.0' => 'Which films in my library have I not seen yet?',
			'assistant.examples.unwatched.1' => 'Which movies have sat unwatched in my library for a long time?',
			'assistant.examples.recentlyAdded.0' => 'What was added this week?',
			'assistant.examples.recentlyAdded.1' => 'Which series were added recently?',
			'assistant.examples.describe.0' => 'Find me a film about space.',
			'assistant.examples.describe.1' => 'I want a slow detective series for a rainy Sunday.',
			'assistant.examples.trending.0' => 'What is popular right now?',
			'assistant.examples.trending.1' => 'Which popular new movies don\'t I have yet?',
			'assistant.examples.request.0' => 'Which thrillers from this year could I add to my library?',
			'assistant.examples.request.1' => 'Find a science fiction series worth requesting.',
			'assistant.examples.trakt.0' => 'Which titles on my Trakt watchlist can I watch here tonight?',
			'assistant.examples.history.0' => 'What did I watch lately?',
			'assistant.examples.history.1' => 'Give me a tip based on what I watched.',
			'assistant.examples.memory.0' => 'What do you remember about me?',
			'assistant.examples.watchStats.0' => 'Who watched the most this week?',
			'assistant.examples.watchStats.1' => 'Who is watching right now?',
			'assistant.examples.together.0' => 'What can I watch with my family tonight?',
			'assistant.examples.servers.0' => 'Which of my servers are online?',
			'assistant.examples.jobs.0' => 'Which tasks are running on my servers now?',
			'assistant.examples.retryJobs.0' => 'Which tasks failed on my servers today? Restart them.',
			'assistant.examples.users.0' => 'Who has access to my servers?',
			'assistant.examples.compare.0' => 'Which films are missing between my servers?',
			'assistant.examples.doctor.0' => 'Check my library for missing episodes.',
			'assistant.examples.doctor.1' => 'Check my library for duplicate films.',
			'assistant.examples.homeRow.0' => 'Make a Home row of action films from the nineties.',
			'assistant.examples.scan.0' => 'Scan all movie libraries on all my servers.',
			'assistant.examples.playback.0' => 'Why is this stream stuttering?',
			'assistant.listening.title' => 'I\'m listening…',
			'assistant.listening.body' => 'Speak your question.',
			'assistant.listening.failed' => 'Text entry failed. Try again.',
			'assistant.working.status' => 'Let me check…',
			'assistant.working.busy' => 'Working on your question…',
			'assistant.working.stillChecking' => 'Found so far. Big P is still checking…',
			'assistant.steps.withServer' => ({required Object server, required Object step}) => '${server} · ${step}',
			'assistant.steps.listServers' => 'Checking servers',
			'assistant.steps.listLibraries' => 'Fetching libraries',
			'assistant.steps.findMedia' => 'Finding the title',
			'assistant.steps.listJobs' => 'Fetching jobs',
			'assistant.steps.listUsers' => 'Fetching users',
			'assistant.steps.scanLibrary' => 'Scanning library',
			'assistant.steps.refreshMetadata' => 'Refreshing metadata',
			'assistant.steps.cancelJob' => 'Cancelling job',
			'assistant.steps.retryJob' => 'Retrying job',
			'assistant.steps.createUser' => 'Creating user',
			'assistant.steps.setUserLibraryAccess' => 'Setting library access',
			'assistant.steps.removeUser' => 'Removing user',
			'assistant.steps.searchCatalog' => 'Searching the catalog',
			'assistant.steps.createHomeRow' => 'Creating home row',
			'assistant.steps.createCollection' => 'Creating collection',
			'assistant.steps.compareServers' => 'Comparing servers',
			'assistant.steps.watchStats' => 'Fetching watch statistics',
			'assistant.steps.myWatching' => 'Checking what you watched',
			'assistant.steps.traktWatchlist' => 'Checking your Trakt watchlist',
			'assistant.steps.recommendTogether' => 'Matching what you both like',
			'assistant.steps.requestStatus' => 'Checking request status',
			'assistant.steps.diagnosePlayback' => 'Diagnosing playback',
			'assistant.steps.changePlayback' => 'Changing playback',
			'assistant.steps.diagnoseLibrary' => 'Diagnosing the library',
			'assistant.steps.trendingTitles' => 'Checking what is trending',
			'assistant.steps.similarTitles' => 'Finding similar titles',
			'assistant.steps.downloadNext' => 'Downloading next episodes',
			'assistant.steps.findSubtitles' => 'Finding subtitles',
			'assistant.steps.downloadSubtitle' => 'Downloading subtitle',
			'assistant.steps.findRequestTitle' => 'Searching Seerr',
			'assistant.steps.discoverRequestTitles' => 'Finding matching titles',
			'assistant.steps.requestTitle' => 'Requesting title',
			'assistant.steps.findTitle' => 'Finding the title',
			'assistant.steps.recallMemory' => 'Checking your memory',
			'assistant.steps.rememberFact' => 'Preparing a memory',
			'assistant.steps.forgetFact' => 'Preparing to forget',
			'assistant.steps.fallback' => 'Working',
			'assistant.jobs.scanLibrary.running' => 'Scan running',
			'assistant.jobs.scanLibrary.done' => 'Scan finished',
			'assistant.jobs.scanLibrary.failed' => 'Scan failed',
			'assistant.jobs.scanLibrary.background' => 'Scan still running in the background',
			'assistant.jobs.scanLibrary.unknown' => 'Scan: status can no longer be determined',
			'assistant.jobs.retryJob.running' => 'Job running',
			'assistant.jobs.retryJob.done' => 'Job finished',
			'assistant.jobs.retryJob.failed' => 'Job failed',
			'assistant.jobs.retryJob.background' => 'Job still running in the background',
			'assistant.jobs.retryJob.unknown' => 'Job: status can no longer be determined',
			'assistant.jobs.kinds.scan_library' => 'Library scan',
			'assistant.jobs.kinds.storage_recheck_roots' => 'Storage check',
			'assistant.result.doneBy' => 'Carried out by Pleya',
			'assistant.result.notDoneBy' => 'Not carried out by Pleya',
			'assistant.result.done' => 'Done',
			'assistant.result.cancel' => 'Cancel',
			'assistant.actions.scanLibrary' => 'Scan started',
			'assistant.actions.refreshMetadata' => 'Metadata refresh started',
			'assistant.actions.cancelJob' => 'Job cancelled',
			'assistant.actions.retryJob' => 'Job restarted',
			'assistant.actions.createUser' => 'User created',
			'assistant.actions.setLibraryAccess' => 'Access changed',
			'assistant.actions.removeUser' => 'User removed',
			'assistant.actions.createHomeRow' => 'Home row created',
			'assistant.actions.createCollection' => 'Collection created',
			'assistant.actions.requestTitle' => 'Request sent',
			'assistant.actions.downloadEpisodes' => 'Download started',
			'assistant.actions.downloadSubtitle' => 'Subtitle downloaded',
			'assistant.actions.changePlayback' => 'Playback changed',
			'assistant.confirm.header' => 'Pleya asks for confirmation',
			'assistant.confirm.titles.scanLibrary' => 'Scan library',
			'assistant.confirm.titles.refreshMetadata' => 'Refresh metadata',
			'assistant.confirm.titles.cancelJob' => 'Cancel job',
			'assistant.confirm.titles.retryJob' => 'Retry job',
			'assistant.confirm.titles.createUser' => 'Create user',
			'assistant.confirm.titles.setLibraryAccess' => 'Change access',
			'assistant.confirm.titles.removeUser' => 'Remove user',
			'assistant.confirm.titles.createHomeRow' => 'Create home row',
			'assistant.confirm.titles.createCollection' => 'Create collection',
			'assistant.confirm.titles.requestTitle' => 'Request title',
			'assistant.confirm.titles.downloadEpisodes' => 'Download episodes',
			'assistant.confirm.titles.downloadSubtitle' => 'Download subtitle',
			'assistant.confirm.titles.changePlayback' => 'Change playback',
			'assistant.confirm.user' => 'User',
			'assistant.confirm.server' => 'Server',
			'assistant.confirm.access' => 'Access',
			'assistant.confirm.allLibraries' => 'All libraries',
			'assistant.confirm.titlesLabel' => 'Titles',
			'assistant.confirm.admin' => 'Admin',
			'assistant.confirm.yes' => 'Yes',
			'assistant.confirm.no' => 'No',
			'assistant.confirm.password' => 'Password',
			'assistant.confirm.passwordPlaceholder' => 'Choose a password',
			'assistant.confirm.passwordNote' => 'This password does not go to Big P or to the AI provider.',
			'assistant.confirm.approve' => 'Confirm',
			'assistant.confirm.create' => 'Create',
			'assistant.notes.plexManagedHomeUser' => 'Managed Plex Home user, with a share on this server.',
			'assistant.notes.plexShare' => 'A share on this Plex server.',
			'assistant.notes.plexHomeMember' => 'Member of your Plex Home. Only the share on this server changes.',
			'assistant.notes.replacesAllAccess' => 'Replaces all existing access of this user on this server.',
			'assistant.ends.noTools' => 'There is nothing Big P can do on your servers right now.',
			'assistant.ends.toolsUnsupported' => 'This model cannot use tools. Pick another model in the Big P settings.',
			'assistant.ends.stepLimit' => 'That took too many steps. Try a shorter question.',
			'assistant.ends.notEntitled' => 'Big P is not available on this account.',
			'assistant.ends.providerUnauthorized' => 'The AI provider rejected the key. Check it in the Big P settings.',
			'assistant.ends.providerUnreachable' => 'The AI provider cannot be reached.',
			'assistant.ends.providerTimeout' => 'The AI provider did not answer in time.',
			'assistant.ends.providerBadResponse' => 'The AI provider gave an unexpected answer.',
			'assistant.ends.nothingChanged' => 'Nothing was changed.',
			'assistant.ends.modelMissing' => 'The chosen model is gone. Pick another one in the Big P settings.',
			'assistant.ends.sourceChanged' => 'Your profile or server connection changed. Run the check again.',
			'assistant.ends.librariesLoading' => 'The libraries are still loading. Try again in a moment.',
			'assistant.ends.unknownLibrary' => 'I do not know that library.',
			'assistant.ends.operationUnavailable' => 'This command could not be carried out with the available server functions.',
			'assistant.ends.permissionDenied' => 'You do not have permission for this administration command on the server.',
			'assistant.ends.malformedToolCall' => 'Something went wrong while looking that up. Please try again.',
			'assistant.ends.checkLimit' => 'The check reached its limit before it covered everything. Ask about a smaller part of the library.',
			'assistant.summonHint' => 'Hold Play/Pause to call Big P',
			'assistant.contextAction' => 'Ask Big P',
			'assistant.settings.title' => 'Set up Big P',
			'assistant.settings.providerHeading' => 'Choose where Big P gets its language model',
			'assistant.settings.ollamaServer' => 'Ollama server',
			'assistant.settings.ollamaServerDescription' => 'Runs on your own network, for example on your NAS.',
			'assistant.settings.ollamaCloud' => 'Ollama Cloud',
			'assistant.settings.ollamaCloudDescription' => 'Models that Ollama runs for you.',
			'assistant.settings.openRouter' => 'OpenRouter',
			'assistant.settings.openRouterDescription' => 'One key for models from several vendors.',
			'assistant.settings.needsAddress' => 'Server address',
			'assistant.settings.needsKey' => 'API key',
			'assistant.settings.dataNote' => 'Your question goes to the provider, with the names of libraries, servers and users needed to answer it. Passwords and tokens stay in Pleya.',
			'assistant.settings.serverUrl' => 'Server address',
			'assistant.settings.serverUrlHint' => 'http://192.168.1.10:11434',
			'assistant.settings.headerName' => 'Extra header name (optional)',
			'assistant.settings.headerValue' => 'Extra header value',
			'assistant.settings.headerHelp' => 'Only needed when the server sits behind a reverse proxy that asks for its own header.',
			'assistant.settings.apiKey' => 'API key',
			'assistant.settings.fetchModels' => 'Fetch models',
			'assistant.settings.modelsHeading' => 'Choose a model',
			'assistant.settings.modelsHelp' => 'Only models that can use tools are listed.',
			'assistant.settings.noToolModels' => 'No models here can use tools. Install or pick one that can.',
			'assistant.settings.test' => 'Test connection',
			'assistant.settings.testOk' => ({required Object model}) => 'Connection works with ${model}',
			'assistant.settings.modelMissing' => 'The chosen model is no longer available.',
			'assistant.settings.save' => 'Save',
			'assistant.settings.change' => 'Change',
			'assistant.settings.disable' => 'Turn off Big P',
			'assistant.settings.disableConfirm' => 'Turn off Big P?',
			'assistant.settings.disableBody' => 'The provider and key are removed from this device. You can set Big P up again at any time.',
			'assistant.settings.unreadableTitle' => 'Replace the Big P setup?',
			'assistant.settings.unreadableBody' => 'Your iCloud keychain holds a Big P setup from a newer Pleya version on another device. This version cannot read it. Replacing it changes the setup on all your devices.',
			'assistant.settings.replace' => 'Replace',
			'assistant.settings.currentModel' => 'Model',
			'assistant.settings.keyStored' => 'Stored, hidden',
			'assistant.settings.errorUrlInvalid' => 'Enter an address that starts with http:// or https://.',
			'assistant.settings.errorHeaderInvalid' => 'This header name or value is not valid.',
			'assistant.settings.errorKeyRequired' => 'Enter the API key.',
			'assistant.settings.errorUnauthorized' => 'The key was rejected.',
			'assistant.settings.errorUnreachable' => 'Server not reachable. Check the address and, for https, the certificate.',
			'assistant.settings.errorTimeout' => 'The server did not answer in time.',
			'assistant.settings.errorToolsUnsupported' => 'This model cannot use tools.',
			'assistant.settings.errorBadResponse' => 'Unexpected answer from the server. Check the address.',
			'assistant.settings.refreshModels' => 'Refresh',
			'assistant.settings.showMore' => ({required Object count}) => 'Show more (${count})',
			'assistant.settings.updatedToday' => 'Updated today',
			'assistant.settings.updatedDays' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Updated yesterday', other: 'Updated ${n} days ago', ), 
			'assistant.settings.updatedMonths' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Updated a month ago', other: 'Updated ${n} months ago', ), 
			'assistant.settings.updatedYears' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: 'Updated a year ago', other: 'Updated ${n} years ago', ), 
			'assistant.settings.contextLength' => ({required Object size}) => '${size} context',
			'assistant.settings.priceFree' => 'Free',
			'assistant.settings.priceLow' => 'Low cost',
			'assistant.settings.priceMedium' => 'Mid-priced',
			'assistant.settings.priceHigh' => 'Expensive',
			'assistant.settings.savedModelGone' => ({required Object model}) => '${model} is no longer offered. Pick another model below.',
			'assistant.settings.updateModel' => 'Update model',
			'assistant.settings.updating' => ({required Object status}) => 'Updating: ${status}',
			'assistant.settings.updateDone' => ({required Object model}) => '${model} is up to date',
			'assistant.settings.pullErrorUnknown' => 'Ollama no longer has this model in its library. Pick another model.',
			'assistant.settings.pullErrorDisk' => 'Not enough disk space on the server to update the model.',
			'assistant.settings.pullErrorFailed' => ({required Object reason}) => 'Updating the model failed: ${reason}',
			'assistant.settings.webSearch' => 'Search the web',
			'assistant.settings.ollamaWebKey' => 'ollama.com key for web search (optional)',
			'assistant.settings.ollamaWebKeyHelp' => 'Without this key Big P searches Wikipedia only.',
			'assistant.settings.webSearchNoteServer' => 'Off by default, so everything stays on your network. When on, the description of a title you look for goes to Wikipedia and, with an ollama.com key, to Ollama\'s web search.',
			'assistant.settings.webSearchNoteCloud' => 'The description of a title you look for goes to Wikipedia and Ollama\'s web search.',
			'assistant.settings.webSearchNoteOpenRouter' => 'The description of a title you look for goes to Wikipedia and OpenRouter\'s web search, which costs roughly 0.005 to 0.007 dollars per search.',
			'assistant.settings.voice' => 'Big P\'s voice',
			'assistant.settings.voiceNote' => 'Short spoken reactions. Never while you dictate or watch something.',
			'assistant.settings.factsOnline' => 'Add online information',
			'assistant.settings.factsOnlineNote' => 'Big P then adds the age rating, genres, runtime, cast, score and streaming services of a title from TMDB, Trakt, TVmaze and Wikidata. Only the title or the title\'s ids go to those services, never your account or profile. With the switch off, Big P uses only your server and Seerr.',
			'assistant.settings.tmdbKey' => 'Your own TMDB key',
			'assistant.settings.tmdbKeyHelp' => 'Free to request at themoviedb.org (Settings > API). Paste the \'API Read Access Token\'. Seerr has its own TMDB, so Big P also works without a key, with fewer details.',
			'assistant.settings.tmdbKeyStored' => 'Key saved',
			'assistant.settings.tmdbKeySave' => 'Save key',
			'assistant.settings.tmdbKeyClear' => 'Clear key',
			'assistant.settings.kidsAges' => 'Children\'s ages (this profile)',
			'assistant.settings.kidsAgesNone' => 'Not set',
			'assistant.settings.kidsAgesClear' => 'Clear ages',
			'assistant.settings.kidsAgesValue' => ({required Object ages}) => '${ages} years',
			'assistant.settings.kidsProfile' => 'Children\'s profile',
			'assistant.settings.kidsProfileNote' => 'Big P only shows titles that suit the children\'s ages. Only for this profile, only on this device.',
			'assistant.settings.kidsProfileLocked' => 'Plex marks this account as restricted, so this is always on.',
			'assistant.settings.kidsProfileNoPin' => 'No profile on this device has a PIN, so anyone can turn this off.',
			'assistant.settings.kidsProfilePinTitle' => 'Turn off with the PIN of',
			'assistant.tasks.working' => ({required Object count, required Object done}) => 'Working on ${count} tasks · ${done} done',
			'assistant.tasks.allDone' => ({required Object count}) => '${count} tasks are done.',
			'assistant.tasks.someDone' => ({required Object done, required Object count}) => '${done} of ${count} tasks done.',
			'assistant.tasks.queued' => 'Queued',
			'assistant.tasks.running' => 'Working',
			'assistant.tasks.waiting' => 'Waiting for confirmation',
			'assistant.tasks.completed' => 'Done',
			'assistant.tasks.failed' => 'Failed',
			'assistant.tasks.cancelled' => 'Cancelled',
			'assistant.tasks.found' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('en'))(n, one: '1 title found', other: '${n} titles found', ), 
			'assistant.tasks.choose' => 'Choose what to request',
			'assistant.tasks.cancelAll' => 'Cancel all',
			'assistant.tasks.numbered' => ({required Object n}) => 'Task ${n}',
			'assistant.tasks.cancelTask' => ({required Object title}) => 'Cancel: ${title}',
			'assistant.youAsked' => 'You asked:',
			'assistant.option.notRequested' => 'Requestable',
			'assistant.displays.missing' => ({required Object count, required Object server, required Object other}) => '${count} titles on ${server} are missing on ${other}',
			'assistant.displays.plays' => ({required Object count}) => '${count}× watched',
			'assistant.displays.noSource' => ({required Object server}) => 'No watch data available for ${server}.',
			'assistant.displays.playsShort' => ({required Object count}) => '${count}×',
			'assistant.displays.watchNow' => 'Right now',
			'assistant.displays.watchDays' => ({required Object n}) => 'Last ${n} days',
			'assistant.displays.nobodyNow' => 'Nobody is watching right now.',
			'assistant.displays.noMoviesNow' => 'No films are streaming right now.',
			'assistant.displays.noShowsNow' => 'No series are streaming right now.',
			'assistant.displays.kindUnknownNow' => ({required Object count}) => '${count} streams are playing whose type this server does not say.',
			'assistant.displays.otherKindNow' => ({required Object count}) => '${count} other streams are playing right now.',
			'assistant.displays.watchNowMovies' => 'Films right now',
			'assistant.displays.watchNowShows' => 'Series right now',
			'assistant.displays.nothingWatched' => 'Nothing was watched in this period.',
			'assistant.displays.partialData' => 'Not every server could be read in time, so this may be incomplete.',
			'assistant.displays.watchTitle' => 'Watch stats',
			'assistant.displays.playsTotal' => 'plays',
			'assistant.clarify.question' => 'Do you mean only what you watched, what the others watched, or everyone?',
			'assistant.clarify.questionHousehold' => 'Do you mean what the others watched, or everyone?',
			'assistant.clarify.me' => ({required Object scope}) => 'What did I watch${scope}?',
			'assistant.clarify.meKind' => ({required Object kind, required Object scope}) => 'Which ${kind} did I watch${scope}?',
			'assistant.clarify.others' => ({required Object scope}) => 'What did the others watch${scope}?',
			'assistant.clarify.othersKind' => ({required Object kind, required Object scope}) => 'Which ${kind} did the others watch${scope}?',
			'assistant.clarify.everyone' => ({required Object scope}) => 'What did everyone watch${scope}?',
			'assistant.clarify.everyoneKind' => ({required Object kind, required Object scope}) => 'Which ${kind} did everyone watch${scope}?',
			'assistant.clarify.today' => ' today',
			'assistant.clarify.week' => ' this week',
			'assistant.clarify.month' => ' this month',
			'assistant.clarify.days' => ({required Object n}) => ' in the last ${n} days',
			'assistant.clarify.movies' => 'films',
			'assistant.clarify.shows' => 'series',
			'assistant.followUp.watchNow' => 'Who is watching right now?',
			'assistant.followUp.watchMonth' => 'Who watched the most in the last 30 days?',
			'assistant.followUp.watchWeek' => 'Who watched the most this week?',
			'assistant.followUp.watchToday' => 'Who watched today?',
			'assistant.followUp.watchYesterday' => 'Who watched yesterday?',
			'assistant.followUp.tonight.0' => 'Pick a comedy from my library for tonight.',
			'assistant.followUp.tonight.1' => 'Find an exciting movie in my library for tonight.',
			'assistant.followUp.tonight.2' => 'Do I have something for the kids?',
			'assistant.followUp.tonight.3' => 'Which series in my library can I start tonight?',
			'assistant.followUp.recent.0' => 'What was added to my library lately?',
			'assistant.followUp.recent.1' => 'Which series were added recently?',
			'assistant.followUp.recent.2' => 'What was added this week?',
			'assistant.followUp.unwatched.0' => 'Which films in my library have I not seen yet?',
			'assistant.followUp.unwatched.1' => 'Which movies have sat unwatched in my library for a long time?',
			'assistant.followUp.popular.0' => 'Which popular films do I not have yet?',
			'assistant.followUp.popular.1' => 'Which popular new movies don\'t I have yet?',
			'assistant.followUp.missingMovies' => 'Which films are missing between my servers?',
			'assistant.followUp.missingShows' => 'Which series are missing between my servers?',
			'assistant.followUp.jobs' => 'Which tasks are running on my servers now?',
			'assistant.followUp.failedJobs' => 'Did any task fail today?',
			'assistant.match.inLibrary' => ({required Object servers}) => 'In your library · ${servers}',
			'assistant.match.maybe' => 'possibly',
			'assistant.match.movie' => 'Movie',
			'assistant.match.show' => 'Series',
			'assistant.match.episode' => 'Episode',
			'assistant.match.episodeCode' => ({required Object season, required Object episode}) => 'S${season} E${episode}',
			'assistant.match.watchOn' => ({required Object services}) => 'On: ${services}',
			'assistant.match.more' => ({required Object count}) => '+${count}',
			'assistant.match.allAges' => 'All',
			'assistant.match.score' => ({required Object score}) => 'Score ${score}',
			'playbackHandoff.button' => 'Pleya Fly',
			'playbackHandoff.description' => 'Keep watching on another device',
			'playbackHandoff.title' => 'Pleya Fly',
			'playbackHandoff.resumeFrom' => ({required Object title, required Object time}) => '${title} · continue from ${time}',
			'playbackHandoff.thisIphone' => 'This iPhone',
			'playbackHandoff.thisIpad' => 'This iPad',
			'playbackHandoff.playingHere' => 'Playing now',
			'playbackHandoff.playingUntil' => 'Plays here until the Apple TV starts',
			'playbackHandoff.tvReady' => 'Apple TV · Pleya open',
			'playbackHandoff.starting' => 'Starting on the Apple TV…',
			'playbackHandoff.switching' => ({required Object profile}) => 'The Apple TV switches to the ${profile} profile…',
			'playbackHandoff.switchingPin' => ({required Object profile}) => 'Enter the PIN for ${profile} on the Apple TV',
			'playbackHandoff.pinNotEntered' => 'PIN not entered on the Apple TV. It keeps playing here.',
			'playbackHandoff.wrongProfile' => 'Uses another profile. Pick your profile on the Apple TV and try again.',
			'playbackHandoff.footer' => 'Not AirPlay: Pleya on the Apple TV plays it by itself. Not listed? Open Pleya on the Apple TV.',
			'playbackHandoff.noneFoundTitle' => 'No Apple TV found',
			'playbackHandoff.noneFound' => 'An Apple TV cannot open Pleya by itself. Open Pleya on your Apple TV and make sure both are on the same Wi-Fi network.',
			'playbackHandoff.searchAgain' => 'Search again',
			'playbackHandoff.failedTitle' => ({required Object name}) => '${name} did not start',
			'playbackHandoff.failedBody' => 'You keep watching here',
			'playbackHandoff.playingOn' => ({required Object name}) => 'Playing on ${name}',
			'playbackHandoff.playingOnBody' => 'Continue with the remote of your Apple TV',
			'playbackHandoff.received' => ({required Object from}) => 'Handed over from ${from}',
			'playbackHandoff.receivedBody' => ({required Object title, required Object time}) => '${title} · continues from ${time}',
			'playbackHandoff.continueOn' => 'Continue watching on',
			'playbackHandoff.phoneReady' => 'Pleya open',
			'playbackHandoff.searchingPhones' => 'Looking for iPhone and iPad…',
			'playbackHandoff.startingOn' => ({required Object name}) => 'Starting on ${name}…',
			'playbackHandoff.switchingOn' => ({required Object name, required Object profile}) => '${name} switches to the ${profile} profile…',
			'playbackHandoff.switchingPinOn' => ({required Object name}) => 'Enter the PIN on ${name}',
			'playbackHandoff.wrongProfileOn' => ({required Object name}) => 'Uses another profile. Pick your profile on ${name} and try again.',
			'playbackHandoff.pinNotEnteredOn' => ({required Object name}) => 'PIN not entered on ${name}. It keeps playing here.',
			'playbackHandoff.noPhoneTitle' => 'No iPhone or iPad found',
			'playbackHandoff.noPhone' => 'An Apple TV cannot open Pleya on your iPhone by itself. Open Pleya on your iPhone or iPad on the same Wi-Fi network.',
			'playbackHandoff.noPhoneHostDown' => 'This Apple TV cannot be found on your network right now. Check that Companion Remote Server is on in Settings and that your server is connected, then search again in a minute.',
			'playbackHandoff.resumeAt' => ({required Object time}) => 'Continue from ${time}',
			'playbackHandoff.playingOnPhoneBody' => 'Pick it up on your iPhone or iPad',
			'flyFollow.playingOn' => ({required Object name}) => 'Playing on ${name}',
			'flyFollow.at' => ({required Object time}) => 'at ${time}',
			'flyFollow.take' => 'Take along',
			'flyFollow.unsupported' => 'Can\'t be taken along: a local folder, Pleya Share or live TV',
			'flyFollow.busy' => ({required Object name}) => 'Watch Together is already running on ${name}',
			'flyFollow.busyHere' => 'Watch Together is already running',
			'flyFollow.unreachable' => 'This profile can\'t reach the server of this title',
			'flyFollow.failedTitle' => 'Taking along didn\'t work',
			'flyFollow.failedBody' => ({required Object name}) => '${name} keeps playing',
			'flyFollow.syncedWith' => ({required Object name}) => 'In sync with ${name}',
			'flyFollow.soundOn' => 'Sound on',
			'flyFollow.tvStopped' => ({required Object name}) => '${name} stopped',
			'flyFollow.tvStoppedBody' => 'Watching along has ended',
			'flyFollow.watchingAlong' => ({required Object name}) => '${name} is watching along',
			'flyFollow.watchingAlongBody' => 'In sync · pausing and seeking apply to both',
			'flyFollow.received' => ({required Object from}) => 'Watching along with ${from}',
			'flyFollow.deviceReady' => ({required Object name}) => '${name} · Pleya open',
			'flyFollow.move' => 'Move',
			'flyFollow.moveSubtitle' => ({required Object device}) => 'Continue on the ${device}, the Apple TV stops',
			'flyFollow.followSubtitle' => ({required Object device}) => 'The Apple TV plays on, the ${device} watches along in sync',
			'flyFollow.followingOn' => ({required Object name}) => 'Taking along to ${name}…',
			'flyFollow.side' => ({required Object device}) => 'Take along starts on the ${device} without sound. Pausing and seeking work on both screens. If the ${device} locks or you close it, the Apple TV plays on.',
			'flyFollow.busyPhone' => 'Watch Together is already running on this phone',
			'localLibrary.playbackUnavailable' => 'Connect to the server or download this video to play.',
			'localLibrary.title' => 'Local library',
			'localLibrary.enable' => 'Store library in advance',
			'localLibrary.description' => 'Keep metadata and posters for all your libraries on this device. The first download can take time and use substantial storage. Videos are not downloaded.',
			'localLibrary.wifiOnly' => 'Only on Wi-Fi',
			'localLibrary.wifiDescription' => 'Pause prefetch on mobile data. Turn off to also allow mobile data.',
			'localLibrary.status' => 'Status',
			'localLibrary.disabled' => 'Prefetch is off. Previously stored content remains available.',
			'localLibrary.syncing' => 'Fetching metadata and posters…',
			'localLibrary.ready' => 'Local library is up to date',
			'localLibrary.wifi' => 'Waiting for Wi-Fi',
			'localLibrary.offline' => 'Offline · showing stored content',
			'localLibrary.storage' => 'Paused · not enough free storage. Nothing has been deleted.',
			'localLibrary.storageUnavailable' => 'Paused · available storage could not be checked',
			'localLibrary.paused' => 'Paused · resumes when Pleya is active',
			'localLibrary.error' => 'Sync incomplete · previously stored content has been kept',
			'localLibrary.progress' => ({required Object count}) => '${count} items processed',
			'localLibrary.usage' => 'Storage used',
			'localLibrary.lastSync' => 'Last successful scan',
			'localLibrary.never' => 'Not yet completed',
			'localLibrary.syncNow' => 'Update now',
			'localLibrary.clear' => 'Clear local library',
			'localLibrary.clearMessage' => 'Remove locally stored library metadata and posters for this profile? Server content and downloaded videos are kept.',
			'localLibrary.afterClear' => 'Local library cleared',
			'localLibrary.chooseAfterClear' => 'Keep prefetch off, or fetch your library again? Your network preference still applies.',
			'localLibrary.keepOff' => 'Turn prefetch off',
			'localLibrary.refill' => 'Fetch library again',
			'settingsStudio.forYou' => 'For you',
			'settingsStudio.connectionsAndProfiles' => 'Connections and profiles',
			'settingsStudio.system' => 'System',
			'settingsStudio.integrations' => 'Integrations',
			'settingsStudio.libraryAndHome' => 'Library & Home',
			'settingsStudio.personal' => 'Personal',
			'settingsStudio.mainTagline' => 'Make Pleya entirely yours.',
			'settingsStudio.tvTagline' => 'Your viewing experience, down to the detail.',
			'settingsStudio.appearanceHeadline' => 'This is how your Pleya looks',
			'settingsStudio.livePreview' => 'Live preview',
			'settingsStudio.yourLibrary' => 'Your library',
			'settingsStudio.viewPreview' => 'View preview',
			'settingsStudio.playbackExperience' => 'Playback experience',
			'settingsStudio.yourWatchlist' => 'Your watchlist',
			'settingsStudio.yourContent' => 'Your content',
			'settingsStudio.lightMode' => 'Light mode',
			'settingsStudio.darkMode' => 'Dark mode',
			'settingsStudio.oledMode' => 'OLED mode',
			_ => null,
		} ?? switch (path) {
			'settingsStudio.systemMode' => 'System mode',
			'settingsStudio.posterView' => 'Poster view',
			'settingsStudio.listView' => 'List view',
			'settingsStudio.libraries' => 'Libraries',
			'settingsStudio.serversAndSources' => 'Servers and sources',
			'settingsStudio.contentAndWindow' => 'Content and window',
			'settingsStudio.quality' => 'Quality',
			'settingsStudio.maintenance' => 'Maintenance',
			'settingsStudio.densityValue' => ({required Object value}) => '${value} of 5',
			'settingsStudio.existingSources' => 'Existing sources',
			'settingsStudio.preferredAudio' => 'Preferred audio language',
			'settingsStudio.preferredSubtitles' => 'Preferred subtitle language',
			'settingsStudio.subtitleWhen' => 'Subtitles always / foreign language / never',
			'settingsStudio.reorderRows' => 'Drag rows into order',
			'settingsStudio.rowVisibility' => 'Show or hide a row',
			'settingsStudio.addOwnRow' => 'Add your own row',
			'settingsStudio.removeOwnRow' => 'Remove your own row',
			'settingsStudio.chooseRowToRemove' => 'Which row?',
			'settingsStudio.hiddenContinueWatching' => 'Manage hidden Continue Watching',
			'settingsStudio.storage' => 'Storage',
			'settingsStudio.managePlex' => 'Manage Plex servers',
			'settingsStudio.manageJellyfin' => 'Manage Jellyfin sources',
			'settingsStudio.manageEmby' => 'Manage Emby sources',
			'settingsStudio.managePleyaServer' => 'Manage Pleya Server sources',
			'settingsStudio.removeSource' => 'Disconnect or remove a source',
			'settingsStudio.linkPlex' => 'Link a Plex account',
			'settingsStudio.addJellyfin' => 'Add Jellyfin',
			'settingsStudio.addEmby' => 'Add Emby',
			'settingsStudio.addPleyaServer' => 'Add Pleya Server',
			'settingsStudio.tvFooterHint' => 'Menu: back · Select: open or switch',
			'settingsStudio.video' => 'Video',
			'settingsStudio.controls' => 'Controls',
			'settingsStudio.diagnostics' => 'Diagnostics',
			'settingsStudio.activeProfile' => 'Active profile',
			'seerrIssues.title' => 'Reports',
			'seerrIssues.subtitle' => 'Problems reported with films and series',
			'seerrIssues.open' => 'Open',
			'seerrIssues.resolved' => 'Resolved',
			'seerrIssues.mine' => 'My reports',
			'seerrIssues.empty' => 'No reports in this view.',
			'seerrIssues.loadMore' => 'Load more',
			'seerrIssues.video' => 'Video',
			'seerrIssues.audio' => 'Audio',
			'seerrIssues.subtitles' => 'Subtitles',
			'seerrIssues.other' => 'Other',
			'seerrIssues.seasonNumber' => ({required Object number}) => 'Season ${number}',
			'seerrIssues.episodeNumber' => ({required Object number}) => 'Episode ${number}',
			'seerrIssues.number' => ({required Object number}) => 'Report #${number}',
			'seerrIssues.unknownAuthor' => 'Unknown user',
			'seerrIssues.reply' => 'Write a reply',
			'seerrIssues.sendReply' => 'Post reply',
			'seerrIssues.resolve' => 'Mark as resolved',
			'seerrIssues.reopen' => 'Reopen report',
			'seerrIssues.unavailable' => 'Reports are unavailable for this account.',
			'seerrIssues.serverUnsupported' => 'This server does not support reports.',
			'seerrIssues.loadFailed' => 'Could not load reports from Seerr.',
			'seerrIssues.changeUnconfirmed' => 'Seerr did not confirm your change. Check the conversation before trying again.',
			'seerrIssues.quickReplies' => 'Quick replies',
			'seerrIssues.quickLooking' => 'Looking into it',
			'seerrIssues.quickNewVersion' => 'I\'ve requested a new version',
			'seerrIssues.quickFixed' => 'Fixed, please try again',
			'seerrIssues.tileOpen' => 'open',
			'seerrIssues.tileResolved' => 'resolved',
			'pleyaNotifications.pushTitle' => 'Push on this device',
			'pleyaNotifications.pushExplanation' => 'Receive new library additions from your own Pleya Server, even when Pleya is closed. iOS asks for permission the first time you turn a category on.',
			'pleyaNotifications.pushOneAccount' => ({required Object name}) => 'On this device, push from this server goes to one account. It now goes to ${name}; turning it on here turns it off there.',
			'pleyaNotifications.pushOffline' => 'Changes will take effect when this device can reach the server again.',
			'pleyaNotifications.pushPending' => 'Push preferences could not be confirmed. Check iOS notification permission and try again.',
			'pleyaNotifications.title' => 'Notifications',
			'pleyaNotifications.subtitle' => 'Choose which updates to receive',
			'pleyaNotifications.settings' => 'Notification preferences',
			'pleyaNotifications.enable' => 'Enable in-app notifications',
			'pleyaNotifications.explanation' => 'Choose which updates to show in Pleya. All categories start turned off.',
			'pleyaNotifications.disabled' => 'Notifications are off. Choose which updates to receive in preferences.',
			'pleyaNotifications.empty' => 'No new updates.',
			'pleyaNotifications.requests' => 'My request updates',
			'pleyaNotifications.reports' => 'My report updates',
			'pleyaNotifications.movies' => 'New films in my libraries',
			'pleyaNotifications.episodes' => 'New episodes in my libraries',
			'pleyaNotifications.releases' => 'Release dates for followed films and series',
			'pleyaNotifications.app' => 'New Pleya versions',
			'pleyaNotifications.manageRequests' => 'New requests to review',
			'pleyaNotifications.manageRequestsTitle' => 'Manage requests',
			'pleyaNotifications.manageReports' => 'New reports from users',
			'pleyaNotifications.version' => ({required Object version}) => 'Pleya ${version} is available',
			'pleyaNotifications.loadPartial' => 'Some updates could not be loaded.',
			'pleyaNotifications.saveFailed' => 'Your preferences could not be saved.',
			_ => null,
		};
	}
}
