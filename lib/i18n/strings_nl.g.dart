///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsNl extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsNl({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  $meta = meta ?? TranslationMetadata(
		    locale: AppLocale.nl,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		super.$meta.setFlatMapFunction($meta.getTranslation); // copy base translations to super.$meta
		$meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <nl>.
	@override final TranslationMetadata<AppLocale, Translations> $meta;

	/// Access flat map
	@override dynamic operator[](String key) => $meta.getTranslation(key) ?? super.$meta.getTranslation(key);

	late final TranslationsNl _root = this; // ignore: unused_field

	@override 
	TranslationsNl $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsNl(meta: meta ?? this.$meta);

	// Translations
	@override late final _TranslationsStatesNl states = _TranslationsStatesNl._(_root);
	@override late final _TranslationsAppNl app = _TranslationsAppNl._(_root);
	@override late final _TranslationsAuthNl auth = _TranslationsAuthNl._(_root);
	@override late final _TranslationsCommonNl common = _TranslationsCommonNl._(_root);
	@override late final _TranslationsScreensNl screens = _TranslationsScreensNl._(_root);
	@override late final _TranslationsUpdateNl update = _TranslationsUpdateNl._(_root);
	@override late final _TranslationsSettingsNl settings = _TranslationsSettingsNl._(_root);
	@override late final _TranslationsSearchNl search = _TranslationsSearchNl._(_root);
	@override late final _TranslationsHotkeysNl hotkeys = _TranslationsHotkeysNl._(_root);
	@override late final _TranslationsFileInfoNl fileInfo = _TranslationsFileInfoNl._(_root);
	@override late final _TranslationsDetailActionsNl detailActions = _TranslationsDetailActionsNl._(_root);
	@override late final _TranslationsMediaMenuNl mediaMenu = _TranslationsMediaMenuNl._(_root);
	@override late final _TranslationsRateSheetNl rateSheet = _TranslationsRateSheetNl._(_root);
	@override late final _TranslationsAccessibilityNl accessibility = _TranslationsAccessibilityNl._(_root);
	@override late final _TranslationsTooltipsNl tooltips = _TranslationsTooltipsNl._(_root);
	@override late final _TranslationsVideoControlsNl videoControls = _TranslationsVideoControlsNl._(_root);
	@override late final _TranslationsUserStatusNl userStatus = _TranslationsUserStatusNl._(_root);
	@override late final _TranslationsMessagesNl messages = _TranslationsMessagesNl._(_root);
	@override late final _TranslationsSubtitlingStylingNl subtitlingStyling = _TranslationsSubtitlingStylingNl._(_root);
	@override late final _TranslationsMpvConfigNl mpvConfig = _TranslationsMpvConfigNl._(_root);
	@override late final _TranslationsDialogNl dialog = _TranslationsDialogNl._(_root);
	@override late final _TranslationsProfilesNl profiles = _TranslationsProfilesNl._(_root);
	@override late final _TranslationsConnectionsNl connections = _TranslationsConnectionsNl._(_root);
	@override late final _TranslationsDiscoverNl discover = _TranslationsDiscoverNl._(_root);
	@override late final _TranslationsMobileDetailNl mobileDetail = _TranslationsMobileDetailNl._(_root);
	@override late final _TranslationsErrorsNl errors = _TranslationsErrorsNl._(_root);
	@override late final _TranslationsNoticesNl notices = _TranslationsNoticesNl._(_root);
	@override late final _TranslationsLibrariesNl libraries = _TranslationsLibrariesNl._(_root);
	@override late final _TranslationsAboutNl about = _TranslationsAboutNl._(_root);
	@override late final _TranslationsServerSelectionNl serverSelection = _TranslationsServerSelectionNl._(_root);
	@override late final _TranslationsHubDetailNl hubDetail = _TranslationsHubDetailNl._(_root);
	@override late final _TranslationsLogsNl logs = _TranslationsLogsNl._(_root);
	@override late final _TranslationsLicensesNl licenses = _TranslationsLicensesNl._(_root);
	@override late final _TranslationsNavigationNl navigation = _TranslationsNavigationNl._(_root);
	@override late final _TranslationsWatchlistNl watchlist = _TranslationsWatchlistNl._(_root);
	@override late final _TranslationsMyPleyaNl myPleya = _TranslationsMyPleyaNl._(_root);
	@override late final _TranslationsLiveTvNl liveTv = _TranslationsLiveTvNl._(_root);
	@override late final _TranslationsCollectionsNl collections = _TranslationsCollectionsNl._(_root);
	@override late final _TranslationsPlaylistsNl playlists = _TranslationsPlaylistsNl._(_root);
	@override late final _TranslationsWatchTogetherNl watchTogether = _TranslationsWatchTogetherNl._(_root);
	@override late final _TranslationsDownloadsNl downloads = _TranslationsDownloadsNl._(_root);
	@override late final _TranslationsShadersNl shaders = _TranslationsShadersNl._(_root);
	@override late final _TranslationsCompanionRemoteNl companionRemote = _TranslationsCompanionRemoteNl._(_root);
	@override late final _TranslationsVideoSettingsNl videoSettings = _TranslationsVideoSettingsNl._(_root);
	@override late final _TranslationsPerformanceOverlayNl performanceOverlay = _TranslationsPerformanceOverlayNl._(_root);
	@override late final _TranslationsExternalPlayerNl externalPlayer = _TranslationsExternalPlayerNl._(_root);
	@override late final _TranslationsMetadataEditNl metadataEdit = _TranslationsMetadataEditNl._(_root);
	@override late final _TranslationsMatchScreenNl matchScreen = _TranslationsMatchScreenNl._(_root);
	@override late final _TranslationsServerTasksNl serverTasks = _TranslationsServerTasksNl._(_root);
	@override late final _TranslationsTraktNl trakt = _TranslationsTraktNl._(_root);
	@override late final _TranslationsTrackersNl trackers = _TranslationsTrackersNl._(_root);
	@override late final _TranslationsAddServerNl addServer = _TranslationsAddServerNl._(_root);
	@override late final _TranslationsAddLocalFolderNl addLocalFolder = _TranslationsAddLocalFolderNl._(_root);
	@override late final _TranslationsPleyaShareNl pleyaShare = _TranslationsPleyaShareNl._(_root);
	@override late final _TranslationsSeerrNl seerr = _TranslationsSeerrNl._(_root);
	@override late final _TranslationsTautulliNl tautulli = _TranslationsTautulliNl._(_root);
	@override late final _TranslationsNowWatchingNl nowWatching = _TranslationsNowWatchingNl._(_root);
	@override late final _TranslationsSourcePickerNl sourcePicker = _TranslationsSourcePickerNl._(_root);
	@override late final _TranslationsUnifiedCatalogNl unifiedCatalog = _TranslationsUnifiedCatalogNl._(_root);
	@override late final _TranslationsTvNavigationNl tvNavigation = _TranslationsTvNavigationNl._(_root);
	@override late final _TranslationsTvMyPleyaNl tvMyPleya = _TranslationsTvMyPleyaNl._(_root);
	@override late final _TranslationsTvAccountMenuNl tvAccountMenu = _TranslationsTvAccountMenuNl._(_root);
	@override late final _TranslationsTvOfflineHomeNl tvOfflineHome = _TranslationsTvOfflineHomeNl._(_root);
	@override late final _TranslationsTvContextMenuNl tvContextMenu = _TranslationsTvContextMenuNl._(_root);
	@override late final _TranslationsLanguageSettingsNl languageSettings = _TranslationsLanguageSettingsNl._(_root);
	@override late final _TranslationsAssistantNl assistant = _TranslationsAssistantNl._(_root);
	@override late final _TranslationsPlaybackHandoffNl playbackHandoff = _TranslationsPlaybackHandoffNl._(_root);
	@override late final _TranslationsFlyFollowNl flyFollow = _TranslationsFlyFollowNl._(_root);
	@override late final _TranslationsLocalLibraryNl localLibrary = _TranslationsLocalLibraryNl._(_root);
	@override late final _TranslationsSettingsStudioNl settingsStudio = _TranslationsSettingsStudioNl._(_root);
	@override late final _TranslationsSeerrIssuesNl seerrIssues = _TranslationsSeerrIssuesNl._(_root);
	@override late final _TranslationsPleyaNotificationsNl pleyaNotifications = _TranslationsPleyaNotificationsNl._(_root);
}

// Path: states
class _TranslationsStatesNl extends TranslationsStatesEn {
	_TranslationsStatesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get emptyTitle => 'Nog niets hier';
	@override String get errorTitle => 'Er ging iets mis';
	@override String get offlineTitle => 'Je bent offline';
	@override String get offlineMessage => 'Maak opnieuw verbinding om dit te laden.';
}

// Path: app
class _TranslationsAppNl extends TranslationsAppEn {
	_TranslationsAppNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Pleya';
}

// Path: auth
class _TranslationsAuthNl extends TranslationsAuthEn {
	_TranslationsAuthNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get signIn => 'Inloggen';
	@override String get signInWithPlex => 'Inloggen met Plex';
	@override String get showQRCode => 'Toon QR-code';
	@override String get authenticate => 'Authenticeren';
	@override String get authenticationTimeout => 'Inloggen is niet voltooid. Probeer het opnieuw.';
	@override String get usingJellyfinInstead => 'Gebruik je een Jellyfin-server? Verbind met Jellyfin';
	@override String get scanQRToSignIn => 'Scan deze QR-code om in te loggen';
	@override String plexLinkInstructions({required Object url}) => 'Of ga naar ${url} en vul deze code in:';
	@override String get preparingCode => 'Code ophalen…';
	@override String get checkingAccount => 'Account controleren…';
	@override String get signingIn => 'Inloggen…';
	@override String confirmAccountTitle({required Object name}) => 'Inloggen als ${name}?';
	@override String get confirmAccountHint => 'Ken je dit account niet? Kies dan Ander account.';
	@override String get confirmAccountContinue => 'Doorgaan';
	@override String get otherAccount => 'Ander account';
	@override String get accountCheckFailed => 'Pleya kon niet nagaan welk account dit is. Je bent niet ingelogd. Probeer het opnieuw.';
	@override String get waitingForAuth => 'Wachten op authenticatie...\nMeld je aan via je browser.';
	@override String get useBrowser => 'Gebruik browser';
	@override String get or => 'of';
	@override String get connectToJellyfin => 'Verbinden met Jellyfin';
	@override String get useQuickConnect => 'Quick Connect gebruiken';
	@override String get quickConnectInstructions => 'Open Quick Connect in Jellyfin en voer deze code in.';
	@override String get quickConnectWaiting => 'Wachten op goedkeuring…';
	@override String get quickConnectCancel => 'Annuleren';
	@override String get quickConnectExpired => 'Quick Connect is verlopen. Probeer opnieuw.';
	@override String get chooseHowToSignIn => 'Kies hoe je inlogt';
	@override String get chooseHowToSignInDescription => 'Pleya verbindt met je Plex- of Jellyfin-mediaserver. Kies er een om te beginnen.';
	@override String get tryAgain => 'Opnieuw proberen';
	@override String get plexTokenLabel => 'Plex-authenticatietoken';
	@override String get plexTokenHint => 'Voer je plex.tv-token in';
	@override String get serviceNotReady => 'Authenticatieservice is nog niet klaar. Probeer het zo opnieuw.';
	@override String get tagline => 'Jouw media, op jouw manier.';
}

// Path: common
class _TranslationsCommonNl extends TranslationsCommonEn {
	_TranslationsCommonNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get cancel => 'Annuleren';
	@override String get save => 'Opslaan';
	@override String get close => 'Sluiten';
	@override String get clear => 'Wissen';
	@override String get reset => 'Resetten';
	@override String get later => 'Later';
	@override String get submit => 'Verzenden';
	@override String get confirm => 'Bevestigen';
	@override String get retry => 'Opnieuw proberen';
	@override String get details => 'Details';
	@override String get logout => 'Uitloggen';
	@override String get unknown => 'Onbekend';
	@override String get refresh => 'Vernieuwen';
	@override String get yes => 'Ja';
	@override String get no => 'Nee';
	@override String get delete => 'Verwijderen';
	@override String get edit => 'Bewerken';
	@override String get shuffle => 'Willekeurig';
	@override String get addTo => 'Toevoegen aan...';
	@override String get createNew => 'Nieuw aanmaken';
	@override String get connect => 'Verbinden';
	@override String get disconnect => 'Verbinding verbreken';
	@override String get play => 'Afspelen';
	@override String get pause => 'Pauzeren';
	@override String get resume => 'Hervatten';
	@override String get share => 'Delen';
	@override String get error => 'Fout';
	@override String get search => 'Zoeken';
	@override String get home => 'Home';
	@override String get back => 'Terug';
	@override String get settings => 'Opties';
	@override String get mute => 'Dempen';
	@override String get ok => 'OK';
	@override String get off => 'Uit';
	@override String get on => 'Aan';
	@override String seasonNumber({required Object number}) => 'Seizoen ${number}';
	@override String episodeNumberTitle({required Object number, required Object title}) => 'Aflevering ${number} - ${title}';
	@override String chapterNumber({required Object number}) => 'Hoofdstuk ${number}';
	@override String get reconnect => 'Opnieuw verbinden';
	@override String get exit => 'Afsluiten';
	@override String get viewAll => 'Alles weergeven';
	@override String get checkingNetwork => 'Netwerk controleren...';
	@override String get refreshingServers => 'Servers vernieuwen...';
	@override String get loadingServers => 'Servers laden...';
	@override String get connectingToServers => 'Verbinden met servers...';
	@override String get startingOfflineMode => 'Offlinemodus starten...';
	@override String get loading => 'Laden...';
	@override String get fullscreen => 'Volledig scherm';
	@override String get exitFullscreen => 'Volledig scherm verlaten';
	@override String get pressBackAgainToExit => 'Druk nogmaals op terug om af te sluiten';
	@override String decreaseValue({required Object label}) => '${label} verlagen';
	@override String increaseValue({required Object label}) => '${label} verhogen';
	@override String get timedOut => 'Dit duurde te lang. Probeer het opnieuw.';
	@override String get online => 'Online';
	@override String get offline => 'Offline';
}

// Path: screens
class _TranslationsScreensNl extends TranslationsScreensEn {
	_TranslationsScreensNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get licenses => 'Licenties';
	@override String get switchProfile => 'Wissel van profiel';
	@override String get whoIsWatching => 'Wie is er aan het kijken?';
	@override String get whoIsWatchingPhone => 'Wie kijkt er?';
	@override String get manageProfiles => 'Profielen beheren';
	@override String get subtitleStyling => 'Ondertitelstijl';
	@override String get mpvConfig => 'mpv.conf';
	@override String get logs => 'Logbestanden';
}

// Path: update
class _TranslationsUpdateNl extends TranslationsUpdateEn {
	_TranslationsUpdateNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get available => 'Update beschikbaar';
	@override String versionAvailable({required Object version}) => 'Versie ${version} is beschikbaar';
	@override String currentVersion({required Object version}) => 'Huidig: ${version}';
	@override String get skipVersion => 'Deze versie overslaan';
	@override String get viewRelease => 'Bekijk release';
	@override String get latestVersion => 'Je hebt de nieuwste versie';
	@override String get checkFailed => 'Kon niet controleren op updates';
	@override String downloadHint({required Object address}) => 'Ga in een browser naar ${address} en installeer de nieuwe versie over deze heen.';
	@override String get openDownloadPage => 'Naar de downloadpagina';
	@override String openDownloadPageFailed({required Object address}) => 'De pagina ging niet open. Ga zelf in een browser naar ${address}.';
}

// Path: settings
class _TranslationsSettingsNl extends TranslationsSettingsEn {
	_TranslationsSettingsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get privacy => 'Privacy';
	@override String get showTraktDiscussions => 'Discussies van Trakt tonen';
	@override String get shareActivity => 'Mijn activiteit delen';
	@override String get shareActivityDescription => 'Anderen in het huishouden zien wat jij keek';
	@override String shareActivityServer({required Object server}) => 'Mijn activiteit delen op ${server}';
	@override String get shareActivitySaveFailed => 'Opslaan lukte niet. Er is niets gewijzigd.';
	@override String get shareActivityUnreadable => 'Deze instelling is niet te lezen. Druk om het opnieuw te proberen.';
	@override String get searchHint => 'Zoek in instellingen';
	@override String get urlLabel => 'URL';
	@override String get title => 'Instellingen';
	@override String get supportDeveloper => 'Steun Pleya';
	@override String get supportDeveloperDescription => 'Doneer via Liberapay om de ontwikkeling te steunen';
	@override String get language => 'Taal';
	@override String get theme => 'Thema';
	@override String get appearance => 'Weergave';
	@override String get videoPlayback => 'Afspelen';
	@override String get videoPlaybackDescription => 'Afspeelgedrag configureren';
	@override String get advanced => 'Geavanceerd';
	@override String get episodePosterMode => 'Afbeelding van afleveringen';
	@override String get seriesPoster => 'Serie poster';
	@override String get seasonPoster => 'Seizoen poster';
	@override String get episodeThumbnail => 'Miniatuur';
	@override String get showHeroSectionDescription => 'Toon uitgelichte inhoud carrousel op startscherm';
	@override String get secondsLabel => 'Seconden';
	@override String get minutesLabel => 'Minuten';
	@override String get secondsShort => 's';
	@override String get minutesShort => 'm';
	@override String durationHint({required Object min, required Object max}) => 'Voer duur in (${min}-${max})';
	@override String get systemTheme => 'Systeem';
	@override String get lightTheme => 'Licht';
	@override String get darkTheme => 'Donker';
	@override String get oledTheme => 'OLED';
	@override String get libraryDensity => 'Dichtheid';
	@override String get compact => 'Compact';
	@override String get comfortable => 'Comfortabel';
	@override String get viewMode => 'Raster- of lijstweergave';
	@override String get gridView => 'Raster';
	@override String get listView => 'Lijst';
	@override String get showHeroSection => 'Hero tonen';
	@override String get hoverExpandCards => 'Kaarten uitklappen bij hover';
	@override String get hoverExpandCardsDescription => 'Toon een voorbeeldkaart met snelknoppen als je over een poster zweeft';
	@override String get continueWatchingAction => 'Actie voor Verder kijken';
	@override String get continueWatchingPlay => 'Afspelen';
	@override String get continueWatchingDetails => 'Details openen';
	@override String get episodeAction => 'Afleveringsactie';
	@override String get episodePlay => 'Afspelen';
	@override String get episodeDetails => 'Details openen';
	@override String get useGlobalHubs => 'Globale hubs gebruiken';
	@override String get useGlobalHubsDescription => 'Toon gecombineerde home-hubs. Anders bibliotheekaanbevelingen gebruiken.';
	@override String get showServerNameOnHubs => 'Servernaam op rijen tonen';
	@override String get showServerNameOnHubsDescription => 'Toon servernamen altijd in hubtitels.';
	@override String get groupLibrariesByServer => 'Bibliotheken per server groeperen';
	@override String get groupLibrariesByServerDescription => 'Groepeer zijbalkbibliotheken onder elke mediaserver.';
	@override String get alwaysKeepSidebarOpen => 'Zijbalk altijd open houden';
	@override String get alwaysKeepSidebarOpenDescription => 'Zijbalk blijft uitgevouwen en inhoudsgebied past zich aan';
	@override String get showUnwatchedCount => 'Onbekeken-aantallen tonen';
	@override String get showUnwatchedCountDescription => 'Toon aantal ongekeken afleveringen bij series en seizoenen';
	@override String get showEpisodeNumberOnCards => 'Afleveringsnummer op kaarten';
	@override String get showEpisodeNumberOnCardsDescription => 'Toon seizoen- en afleveringsnummer op afleveringskaarten';
	@override String get showSeasonPostersOnTabs => 'Seizoensposters op tabbladen';
	@override String get showSeasonPostersOnTabsDescription => 'Toon de poster van elk seizoen boven het tabblad';
	@override String get liquidGlass => 'Liquid Glass';
	@override String get liquidGlassDescription => 'Glazen oppervlakken op de tabbalk, de speler en knoppen.';
	@override String get tvFullCardLayout => 'Volledige tv-kaarten';
	@override String get tvFullCardLayoutDescription => 'Gebruik tv-kaarten met alleen afbeeldingen en namen van acteurs als overlay';
	@override String get focusGlow => 'Focusgloed';
	@override String get focusGlowDescription => 'Toon een zachte gloed rond de kaart met focus';
	@override String get tvShowTitlesUnderPosters => 'Toon titels onder posters';
	@override String get tvShowTitlesUnderPostersDescription => 'Druk de titel af onder elke poster in de catalogus';
	@override String get tvReduceMotion => 'Verminder beweging';
	@override String get tvReduceMotionDescription => 'Gebruik directe overgangen in plaats van kruisvervagingen en schuifanimaties in de hele app';
	@override String get tvHeroClearLogo => 'Toon logo op uitgelichte banner';
	@override String get tvHeroClearLogoDescription => 'Toon het logo van een titel op de startbanner in plaats van de gedrukte titel';
	@override String get tvHeroAutoAdvance => 'Wissel uitgelichte banner automatisch';
	@override String get tvHeroAutoAdvanceDescription => 'Wissel na een paar seconden vanzelf tussen uitgelichte titels';
	@override String get visualEffects => 'Visuele effecten';
	@override String get visualEffectsAuto => 'Automatisch';
	@override String get visualEffectsAutoDescription => 'Vermindert effecten automatisch op apparaten met beperkte prestaties';
	@override String get visualEffectsFull => 'Volledig';
	@override String get visualEffectsReduced => 'Verminderd';
	@override String get visualEffectsReducedDescription => 'Minder animaties en artwork met een lagere resolutie';
	@override String get hideSpoilers => 'Spoilers verbergen';
	@override String get hideSpoilersDescription => 'Vervaag miniaturen en beschrijvingen voor niet-bekeken afleveringen';
	@override String get playerBackend => 'Speler backend';
	@override String get exoPlayer => 'ExoPlayer (Aanbevolen)';
	@override String get mpv => 'mpv';
	@override String get hardwareDecoding => 'Hardwaredecodering';
	@override String get hardwareDecodingDescription => 'Gebruik hardware versnelling indien beschikbaar';
	@override String get bufferSize => 'Bufferomvang';
	@override String bufferSizeMB({required Object size}) => '${size}MB';
	@override String get bufferSizeAuto => 'Auto (Aanbevolen)';
	@override String bufferSizeWarning({required Object heap, required Object size}) => '${heap}MB geheugen beschikbaar. Een buffer van ${size}MB kan afspelen beïnvloeden.';
	@override String get defaultQualityTitle => 'Standaardkwaliteit';
	@override String get defaultQualityDescription => 'Wordt gebruikt bij het starten van de weergave. Lagere waarden verminderen de bandbreedte.';
	@override String get displayMaxResolutionTitle => 'Maximale resolutie';
	@override String get displayMaxResolutionDescription => 'Begrenst wat dit apparaat aan een server vraagt, ook als het bestand groter is.';
	@override String displayMaxResolutionNow({required Object resolution}) => 'gedetecteerd: ${resolution}';
	@override late final _TranslationsSettingsDisplayMaxResolutionOptionsNl displayMaxResolutionOptions = _TranslationsSettingsDisplayMaxResolutionOptionsNl._(_root);
	@override late final _TranslationsSettingsDisplayMaxResolutionOptionDescriptionsNl displayMaxResolutionOptionDescriptions = _TranslationsSettingsDisplayMaxResolutionOptionDescriptionsNl._(_root);
	@override String get subtitleStyling => 'Ondertitelstijl';
	@override String get subtitleStylingDescription => 'Pas ondertitel uiterlijk aan';
	@override String get smallSkipDuration => 'Kleine sprong vooruit / terug';
	@override String get largeSkipDuration => 'Grote sprong vooruit / terug';
	@override String get rewindOnResume => 'Terugspoelen bij hervatten';
	@override String secondsUnit({required Object seconds}) => '${seconds} seconden';
	@override String get defaultSleepTimer => 'Standaard slaaptimer';
	@override String minutesUnit({required Object minutes}) => 'bij ${minutes} minuten';
	@override String get rememberTrackSelections => 'Gekozen sporen onthouden';
	@override String get rememberTrackSelectionsDescription => 'Een taal die je tijdens een serie kiest, geldt voor de volgende afleveringen. Reist via iCloud mee naar je andere Apple-toestellen.';
	@override String get writeSeriesLanguageToServer => 'Serietaal naar server schrijven';
	@override String get writeSeriesLanguageToServerDescription => 'Schrijft de keuze ook op de serie in Plex, zodat Android, Windows en de officiële Plex-apps hem volgen. Lukt dat niet, dan blijft je Pleya-voorkeur gewoon gelden.';
	@override String get showChapterMarkersOnTimeline => 'Hoofdstukmarkeringen in tijdlijn';
	@override String get showChapterMarkersOnTimelineDescription => 'Verdeel de tijdlijn bij hoofdstukgrenzen';
	@override String get clickVideoTogglesPlayback => 'Klik op video om pauze te schakelen';
	@override String get clickVideoTogglesPlaybackDescription => 'Klik op video om af te spelen/pauzeren in plaats van bediening te tonen.';
	@override String get videoPlayerControls => 'Videospeler bediening';
	@override String get keyboardShortcuts => 'Toetsenbord sneltoetsen';
	@override String get keyboardShortcutsDescription => 'Pas toetsenbord sneltoetsen aan';
	@override String get videoPlayerNavigation => 'Videospeler navigatie';
	@override String get videoPlayerNavigationDescription => 'Gebruik pijltjestoetsen om door de videospeler bediening te navigeren';
	@override String get watchTogetherRelay => 'Samen-kijken-relay';
	@override String get watchTogetherRelayDescription => 'Stel een aangepaste relay in. Iedereen moet dezelfde server gebruiken.';
	@override String get watchTogetherRelayHint => 'https://mijn-relay.voorbeeld.nl';
	@override String get crashReporting => 'Crashrapportage';
	@override String get crashReportingDescription => 'Crashrapporten verzenden om de app te verbeteren';
	@override String get debugLogging => 'Debuglogging';
	@override String get debugLoggingDescription => 'Schakel gedetailleerde logging in voor probleemoplossing';
	@override String get viewLogs => 'Logboeken bekijken';
	@override String get viewLogsDescription => 'Bekijk applicatie logs';
	@override String get clearCache => 'Cache wissen';
	@override String get clearCacheDescription => 'Wis gecachete afbeeldingen en gegevens. Inhoud kan langzamer laden.';
	@override String get clearCacheSuccess => 'Cache succesvol gewist';
	@override String get resetSettings => 'Instellingen herstellen';
	@override String get resetSettingsDescription => 'Standaardinstellingen herstellen. Dit kan niet ongedaan worden gemaakt.';
	@override String get resetSettingsSuccess => 'Instellingen succesvol gereset';
	@override String get backup => 'Back-up';
	@override String get exportSettings => 'Instellingen exporteren';
	@override String get exportSettingsDescription => 'Sla je voorkeuren op in een bestand';
	@override String get exportSettingsSuccess => 'Instellingen geëxporteerd';
	@override String get exportSettingsFailed => 'Kon instellingen niet exporteren';
	@override String get importSettings => 'Instellingen importeren';
	@override String get importSettingsDescription => 'Voorkeuren herstellen vanuit een bestand';
	@override String get importSettingsConfirm => 'Hiermee worden je huidige instellingen vervangen. Doorgaan?';
	@override String get importSettingsSuccess => 'Instellingen geïmporteerd';
	@override String get importSettingsFailed => 'Kon instellingen niet importeren';
	@override String get importSettingsInvalidFile => 'Dit bestand is geen geldige Pleya-export';
	@override String get importSettingsNoUser => 'Meld je aan voordat je instellingen importeert';
	@override String get icloudSync => 'iCloud-synchronisatie';
	@override String get icloudSyncDescription => 'Houd je voorkeuren gesynchroniseerd op al je Apple-apparaten';
	@override String get icloudSyncUnavailable => 'Log in bij iCloud op dit apparaat om instellingen te synchroniseren';
	@override String get icloudSyncEnableFailed => 'Kon iCloud-synchronisatie van instellingen niet inschakelen';
	@override String get icloudSyncLegacyPeer => 'Een ander Apple-apparaat gebruikt nog een oudere Pleya-versie, waardoor instellingen er niet mee worden gedeeld. Werk Pleya overal bij om weer te synchroniseren.';
	@override String get icloudSyncStatusSyncing => 'Synchroniseren…';
	@override String icloudSyncStatusLastSent({required Object time}) => 'Laatst verzonden naar iCloud om ${time}';
	@override String get icloudSyncStatusError => 'Kon iCloud niet bereiken. Je instellingen zijn opgeslagen op dit apparaat.';
	@override String get icloudSyncStatusQuota => 'iCloud heeft geen ruimte meer voor instellingen, dus niet alles wordt verzonden.';
	@override String get icloudSyncStatusOversize => 'Sommige instellingen zijn te groot om te verzenden en blijven op dit apparaat.';
	@override String get shortcutsReset => 'Sneltoetsen gereset naar standaard';
	@override String get about => 'Over Pleya';
	@override String get aboutDescription => 'App informatie en licenties';
	@override String get updates => 'Updates';
	@override String get updateAvailable => 'Update beschikbaar';
	@override String get checkForUpdates => 'Controleer op updates';
	@override String get autoCheckUpdatesOnStartup => 'Automatisch controleren op updates bij opstarten';
	@override String get autoCheckUpdatesOnStartupDescription => 'Melden wanneer er bij start een update beschikbaar is';
	@override String get validationErrorEnterNumber => 'Voer een geldig nummer in';
	@override String validationErrorDuration({required Object min, required Object max, required Object unit}) => 'Duur moet tussen ${min} en ${max} ${unit} zijn';
	@override String shortcutAlreadyAssigned({required Object action}) => 'Sneltoets al toegewezen aan ${action}';
	@override String shortcutUpdated({required Object action}) => 'Sneltoets bijgewerkt voor ${action}';
	@override String get autoSkip => 'Automatisch overslaan';
	@override String get autoSkipIntro => 'Intro automatisch overslaan';
	@override String get autoSkipIntroDescription => 'Intro-markeringen in afleveringen na enkele seconden automatisch overslaan';
	@override String get autoSkipCredits => 'Credits automatisch overslaan';
	@override String get autoSkipCreditsDescription => 'Credits automatisch overslaan en volgende aflevering afspelen';
	@override String get forceSkipMarkerFallback => 'Fallback bij ontbrekende marker';
	@override String get forceSkipMarkerFallbackDescription => 'Gebruik hoofdstuktitelpatronen, zelfs wanneer Plex markeringen heeft';
	@override String get autoSkipDelay => 'Vertraging voor overslaan';
	@override String autoSkipDelayDescription({required Object seconds}) => '${seconds} seconden wachten voor automatisch overslaan';
	@override String get introPattern => 'Herkenningspatroon intro';
	@override String get introPatternDescription => 'Reguliere expressie om intromarkeringen in hoofdstuktitels te herkennen';
	@override String get creditsPattern => 'Herkenningspatroon credits';
	@override String get creditsPatternDescription => 'Reguliere expressie om aftitelingmarkeringen in hoofdstuktitels te herkennen';
	@override String get invalidRegex => 'Ongeldige reguliere expressie';
	@override String get downloads => 'Downloads';
	@override String get downloadsDescription => 'Opslaglocatie, alleen wifi, automatisch verwijderen';
	@override String get downloadLocationDescription => 'Kies waar gedownloade content wordt opgeslagen';
	@override String get downloadLocationDefault => 'Standaard (App-opslag)';
	@override String get downloadLocationCustom => 'Aangepaste Locatie';
	@override String get selectFolder => 'Selecteer Map';
	@override String get resetToDefault => 'Herstel naar Standaard';
	@override String currentPath({required Object path}) => 'Huidig: ${path}';
	@override String get downloadLocationChanged => 'Downloadlocatie gewijzigd';
	@override String get downloadLocationReset => 'Downloadlocatie hersteld naar standaard';
	@override String get downloadLocationInvalid => 'Geselecteerde map is niet beschrijfbaar';
	@override String get downloadLocationSelectError => 'Kan map niet selecteren';
	@override String get downloadOnWifiOnly => 'Alleen via wifi downloaden';
	@override String get downloadOnWifiOnlyDescription => 'Voorkom downloads bij gebruik van mobiele data';
	@override String get autoRemoveWatchedDownloads => 'Bekeken downloads automatisch verwijderen';
	@override String get autoRemoveWatchedDownloadsDescription => 'Bekeken downloads automatisch verwijderen';
	@override String get cellularDownloadBlocked => 'Downloads zijn geblokkeerd via mobiel netwerk. Gebruik WiFi of wijzig de instelling.';
	@override String get maxVolume => 'Maximaal volume';
	@override String get maxVolumeDescription => 'Volume boven 100% toestaan voor stille media';
	@override String maxVolumePercent({required Object percent}) => '${percent}%';
	@override String get discordRichPresence => 'Discord Rich Presence';
	@override String get discordRichPresenceDescription => 'Toon op Discord wat je aan het kijken bent';
	@override String get trakt => 'Trakt';
	@override String get traktDescription => 'Kijkgeschiedenis synchroniseren met Trakt';
	@override String get trackers => 'Trackers';
	@override String get trackersDescription => 'Voortgang synchroniseren met Trakt, MyAnimeList, AniList en Simkl';
	@override String get requests => 'Aanvragen';
	@override String get requestsDescription => 'Vraag films en series aan via Jellyseerr of Overseerr';
	@override String get libraryVisibility => 'Zichtbaarheid per bibliotheek';
	@override String get libraryVisibilityDescription => 'Kies welke bibliotheken in het menu verschijnen';
	@override String get companionRemoteServer => 'Companion-afstandsbediening';
	@override String get companionRemoteServerDescription => 'Sta mobiele apparaten op je netwerk toe om deze app te bedienen';
	@override String get pleyaFlyReceive => 'Pleya Fly ontvangen';
	@override String get pleyaFlyReceiveDescription => 'Een Apple TV kan het afspelen hierheen sturen. Pleya moet open staan.';
	@override String get autoPip => 'Picture-in-Picture automatisch';
	@override String get autoPipDescription => 'Ga naar picture-in-picture bij verlaten tijdens afspelen';
	@override String get matchContentFrameRate => 'Inhoudsframesnelheid afstemmen';
	@override String get matchContentFrameRateDescription => 'Stem schermverversing af op videocontent';
	@override String get matchRefreshRate => 'Verversingssnelheid afstemmen';
	@override String get matchRefreshRateDescription => 'Stem schermverversing af in volledig scherm';
	@override String get matchDynamicRange => 'Dynamisch bereik afstemmen';
	@override String get matchDynamicRangeDescription => 'Schakel HDR in voor HDR-content en daarna terug naar SDR';
	@override String get displaySwitchDelay => 'Wachttijd voor displaywissel';
	@override String get tunneledPlayback => 'Getunnelde weergave';
	@override String get tunneledPlaybackDescription => 'Gebruik videotunneling. Schakel uit als HDR-afspelen zwart beeld geeft.';
	@override String get dvConversionMode => 'Dolby Vision-conversie';
	@override String get dvConversionModeDescription => 'Kies hoe ExoPlayer Dolby Vision Profile 7-bestanden verwerkt.';
	@override String get dvConversionAuto => 'Auto';
	@override String get dvConversionNative => 'Native / uitgeschakeld';
	@override String get dvConversionDv81 => 'P7 → P8.1';
	@override String get dvConversionHevcStrip => 'P7 → HEVC';
	@override String get dvConversionAutoDescription => 'Gebruik apparaatdetectie en normaal fallbackgedrag';
	@override String get dvConversionNativeDescription => 'Forceer native DV7 en onderdruk DV-conversie opnieuw proberen';
	@override String get dvConversionDv81Description => 'Forceer inline RPU-conversie naar Dolby Vision-profiel 8.1';
	@override String get dvConversionHevcStripDescription => 'Strip Dolby Vision RPU/EL-lagen en presenteer gewone HEVC';
	@override String get requireProfileSelectionOnOpen => 'Profielkeuze bij opstart';
	@override String get requireProfileSelectionOnOpenDescription => 'Toon profielselectie telkens wanneer de app wordt geopend';
	@override String get forceTvMode => 'TV-modus forceren';
	@override String get forceTvModeDescription => 'Forceer TV-indeling. Voor apparaten zonder autodetectie. Herstart vereist.';
	@override String get startInFullscreen => 'Starten in volledig scherm';
	@override String get startInFullscreenDescription => 'Open Pleya bij het starten in volledig scherm';
	@override String get exitFullscreenOnPlayerClose => 'Volledig scherm verlaten bij sluiten speler';
	@override String get exitFullscreenOnPlayerCloseDescription => 'Verlaat automatisch volledig scherm wanneer de videospeler wordt gesloten';
	@override String get autoHidePerformanceOverlay => 'Prestatie-overlay automatisch verbergen';
	@override String get autoHidePerformanceOverlayDescription => 'Laat de prestatie-overlay meevervagen met de afspeelknoppen';
	@override String get showNavBarLabels => 'Navigatielabels tonen';
	@override String get showNavBarLabelsDescription => 'Tekstlabels onder de pictogrammen van de navigatiebalk weergeven';
	@override String get startupSection => 'Startpagina kiezen';
	@override String get startupSectionDescription => 'Kies welke sectie Pleya opent bij het opstarten';
	@override String get liveTvDefaultFavorites => 'Live TV: favorieten standaard';
	@override String get liveTvDefaultFavoritesDescription => 'Toon alleen favoriete zenders bij het openen van Live TV';
	@override String get display => 'Scherm';
	@override String get homeScreen => 'Home';
	@override String get navigation => 'Navigatie';
	@override String get window => 'Venster';
	@override String get content => 'Inhoud';
	@override String get player => 'Speler';
	@override String get seekAndTiming => 'Zoeken en timing';
	@override String get audio => 'Audio';
	@override String get audioSyncOffsetDescription => 'Verschuif audio ten opzichte van beeld voor elke titel';
	@override String get behavior => 'Gedrag';
	@override String get personalizedRecommendations => 'Gepersonaliseerde aanbevelingen';
	@override String get personalizedRecommendationsDescription => 'Leert je smaak op dit apparaat voor Aanbevolen voor jou en meer. Er verlaat niets je apparaat.';
	@override String get sectionLibrary => 'App en afspelen';
	@override String get sectionIntegrations => 'Koppelingen';
	@override String get homeLayout => 'Home aanpassen';
	@override String get homeLayoutDescription => 'Herschik of verberg de rijen op het beginscherm';
	@override String get homeLayoutEmpty => 'Open het beginscherm één keer, dan kunnen de rijen geladen worden';
	@override String get homeLayoutMoveUp => 'Omhoog';
	@override String get homeLayoutMoveDown => 'Omlaag';
}

// Path: search
class _TranslationsSearchNl extends TranslationsSearchEn {
	_TranslationsSearchNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get hint => 'Zoek films, series, muziek...';
	@override String get tryDifferentTerm => 'Probeer een andere zoekterm';
	@override String get searchYourMedia => 'Zoek in je media';
	@override String get enterTitleActorOrKeyword => 'Voer een titel, acteur of trefwoord in';
	@override String get recentSearches => 'Recent gezocht';
	@override String get clearHistory => 'Wissen';
	@override late final _TranslationsSearchFiltersNl filters = _TranslationsSearchFiltersNl._(_root);
	@override String get errorTitle => 'Zoeken mislukt';
	@override String get errorNetwork => 'Kon je servers niet bereiken. Controleer je verbinding en probeer het opnieuw.';
	@override String get noServersTitle => 'Geen servers beschikbaar';
	@override String get noServersBody => 'Voeg een server toe of verbind ermee om je media te doorzoeken.';
	@override String get voiceSearch => 'Spraakzoeken';
	@override String resultCount({required Object count}) => '${count} resultaten';
	@override String get oneResult => '1 resultaat';
	@override String get noResultsShort => 'geen resultaten';
	@override String get nothingOnServersTitle => 'Niets gevonden op je servers';
	@override String nothingOnServersBody({required Object count}) => 'Geen van je ${count} mediaservers heeft een titel die hierop lijkt.';
	@override String get nothingOnOneServerBody => 'Je mediaserver heeft geen titel die hierop lijkt.';
	@override String get resultsIncomplete => 'Deze resultaten zijn mogelijk niet compleet. Wat je zoekt kan er toch staan.';
	@override String get searchOnRequests => 'Zoek op Aanvragen';
}

// Path: hotkeys
class _TranslationsHotkeysNl extends TranslationsHotkeysEn {
	_TranslationsHotkeysNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String setShortcutFor({required Object actionName}) => 'Stel sneltoets in voor ${actionName}';
	@override String get clearShortcut => 'Wis sneltoets';
	@override String get noShortcutSet => 'Geen sneltoets ingesteld';
	@override String get currentShortcut => 'Huidige sneltoets:';
	@override late final _TranslationsHotkeysActionsNl actions = _TranslationsHotkeysActionsNl._(_root);
}

// Path: fileInfo
class _TranslationsFileInfoNl extends TranslationsFileInfoEn {
	_TranslationsFileInfoNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Bestand info';
	@override String get video => 'Video';
	@override String get audio => 'Audio';
	@override String get file => 'Bestand';
	@override String get advanced => 'Geavanceerd';
	@override String get codec => 'Codec';
	@override String get resolution => 'Resolutie';
	@override String get bitrate => 'Bitrate';
	@override String get frameRate => 'Frame rate';
	@override String get aspectRatio => 'Beeldverhouding';
	@override String get profile => 'Profiel';
	@override String get bitDepth => 'Bit diepte';
	@override String get colorSpace => 'Kleurruimte';
	@override String get colorRange => 'Kleurbereik';
	@override String get colorPrimaries => 'Kleurprimaires';
	@override String get chromaSubsampling => 'Chroma subsampling';
	@override String get channels => 'Kanalen';
	@override String get subtitles => 'Ondertitels';
	@override String get overallBitrate => 'Totale bitrate';
	@override String get path => 'Pad';
	@override String get size => 'Grootte';
	@override String get container => 'Container';
	@override String get duration => 'Duur';
	@override String get optimizedForStreaming => 'Geoptimaliseerd voor streaming';
	@override String get has64bitOffsets => '64-bit Offsets';
}

// Path: detailActions
class _TranslationsDetailActionsNl extends TranslationsDetailActionsEn {
	_TranslationsDetailActionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get watchlist => 'Kijklijst';
	@override String get trailer => 'Trailer';
	@override String get watched => 'Gezien';
	@override String get download => 'Download';
	@override String get more => 'Meer';
	@override String timeLeft({required Object time}) => 'nog ${time}';
}

// Path: mediaMenu
class _TranslationsMediaMenuNl extends TranslationsMediaMenuEn {
	_TranslationsMediaMenuNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get addToPlaylistOrCollection => 'Toevoegen aan afspeellijst / collectie';
	@override String get addToPlaylist => 'Toevoegen aan afspeellijst';
	@override String get watch => 'Kijken';
	@override String get manage => 'Beheren';
	@override String get moreWaysToWatch => 'Meer manieren om te kijken';
	@override String get markAsWatched => 'Markeer als gekeken';
	@override String get markAsUnwatched => 'Markeer als ongekeken';
	@override String get removeFromContinueWatching => 'Verwijderen uit Verder kijken';
	@override String get hideFromContinueWatching => 'Verbergen uit Verder kijken';
	@override String get cwScopeThisDevice => 'Alleen op dit apparaat';
	@override String get cwScopeAllSources => 'Op alle bronnen';
	@override String cwScopeMixed({required Object server, required Object local}) => '${server} op de server, ${local} alleen hier';
	@override String get cwScopePartlyLocal => 'Deels alleen op dit apparaat';
	@override String get viewDetails => 'Details bekijken';
	@override String get goToSeries => 'Ga naar serie';
	@override String get shufflePlay => 'Willekeurig afspelen';
	@override String get shuffleNotAvailableOffline => 'Shuffle is offline niet beschikbaar';
	@override String get fileInfo => 'Bestandsinformatie';
	@override String get deleteFromServer => 'Verwijderen van server';
	@override String get confirmDelete => 'Deze media en bestanden van je server verwijderen?';
	@override String get deleteMultipleWarning => 'Dit omvat alle afleveringen en hun bestanden.';
	@override String get pleyaServerDeletesFiles => 'Pleya Server wist de bestanden van de opslag. Dat is niet terug te draaien.';
	@override String get pleyaDeletionDisabled => 'Bestanden wissen staat uit op deze Pleya Server. Er is niets verwijderd.';
	@override String get pleyaDeletionReadOnly => 'De opslag van deze titel is op Pleya Server alleen-lezen gekoppeld. Er is niets verwijderd.';
	@override String get pleyaDeletionRootOverlap => 'De map van deze titel hoort ook bij een andere bibliotheek. Er is niets verwijderd.';
	@override String get pleyaDeletionScanInProgress => 'Pleya Server scant deze bibliotheek. Er is niets verwijderd; probeer het na de scan opnieuw.';
	@override String get pleyaDeletionStorageUnavailable => 'Pleya Server kan de opslag van deze titel nu niet bereiken. Er is niets verwijderd.';
	@override String pleyaDeletionIncomplete({required Object removed, required Object paths}) => 'Niet alles is gewist: ${removed} bestanden weg. Deze bleven staan: ${paths}';
	@override String get mediaDeletedSuccessfully => 'Media-item succesvol verwijderd';
	@override String get mediaFailedToDelete => 'Verwijderen van media-item mislukt';
	@override String get plexDeletionDisabled => 'Plex weigert de verwijdering. Zet ‘Media verwijderen toestaan’ aan in de Plex-serverinstellingen en probeer opnieuw.';
	@override String get plexDeletionFilesNotRemovable => 'Plex kon dit niet verwijderen. Controleer op de server of Plex de bestanden mag verwijderen (rechten op de map, schijf beschikbaar).';
	@override String get plexDeletionRefusedUnknown => 'Plex weigert de verwijdering. Controleer of ‘Media verwijderen toestaan’ aan staat in de Plex-serverinstellingen en of Plex de bestanden mag verwijderen (rechten op de map, schijf beschikbaar).';
	@override String get deletionForbidden => 'De server weigert het verwijderen: dit account mag daar geen media verwijderen. Sta verwijderen toe voor dit account in de serverinstellingen (in Jellyfin en Emby: ‘Verwijderen van media toestaan’) en probeer opnieuw.';
	@override String get plexDeletionForbidden => 'Plex weigert het verwijderen: dit account mag op deze server geen media verwijderen. Verwijder het vanuit het account dat eigenaar is van de server.';
	@override String get deleteServerGone => 'De server van dit item is niet verbonden. Er is niets verwijderd.';
	@override String get rate => 'Beoordelen';
	@override String get playFromBeginning => 'Afspelen vanaf het begin';
	@override String get playVersion => 'Versie afspelen...';
}

// Path: rateSheet
class _TranslationsRateSheetNl extends TranslationsRateSheetEn {
	_TranslationsRateSheetNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Beoordelen';
	@override String get server => 'Server';
	@override String starValue({required Object rating}) => '${rating} / 5';
	@override String scoreValue({required Object score}) => '${score} / 10';
	@override String get setScore => 'Score instellen';
	@override String get notRated => 'Niet beoordeeld';
	@override String get liked => 'Geliket';
	@override String get notLiked => 'Niet geliket';
	@override String get saved => 'Opgeslagen';
	@override String get notAvailable => 'Geen match gevonden';
	@override String get noConnectedTrackers => 'Verbind een tracker in Instellingen om daar te beoordelen.';
}

// Path: accessibility
class _TranslationsAccessibilityNl extends TranslationsAccessibilityEn {
	_TranslationsAccessibilityNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get scrollCrown => 'Door de pagina scrollen';
	@override String mediaCardMovie({required Object title}) => '${title}, film';
	@override String mediaCardShow({required Object title}) => '${title}, TV-serie';
	@override String mediaCardEpisode({required Object title, required Object episodeInfo}) => '${title}, ${episodeInfo}';
	@override String mediaCardSeason({required Object title, required Object seasonInfo}) => '${title}, ${seasonInfo}';
	@override String get mediaCardWatched => 'bekeken';
	@override String mediaCardPartiallyWatched({required Object percent}) => '${percent} procent bekeken';
	@override String get mediaCardUnwatched => 'niet bekeken';
	@override String get tapToPlay => 'Tik om af te spelen';
}

// Path: tooltips
class _TranslationsTooltipsNl extends TranslationsTooltipsEn {
	_TranslationsTooltipsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get shufflePlay => 'Willekeurig afspelen';
	@override String get playTrailer => 'Trailer afspelen';
	@override String get markAsWatched => 'Markeer als gekeken';
	@override String get markAsUnwatched => 'Markeer als ongekeken';
}

// Path: videoControls
class _TranslationsVideoControlsNl extends TranslationsVideoControlsEn {
	_TranslationsVideoControlsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get audioLabel => 'Audio';
	@override String get subtitlesLabel => 'Ondertitels';
	@override String get subtitlesPreparing => 'Ondertitels voorbereiden';
	@override String get subtitlesPrepareFailed => 'Ondertitels konden niet worden voorbereid';
	@override String get subtitlesPrepareRetry => 'Opnieuw';
	@override String get resetToZero => 'Reset naar 0ms';
	@override String addTime({required Object amount, required Object unit}) => '+${amount}${unit}';
	@override String minusTime({required Object amount, required Object unit}) => '-${amount}${unit}';
	@override String playsLater({required Object label}) => '${label} speelt later af';
	@override String playsEarlier({required Object label}) => '${label} speelt eerder af';
	@override String get noOffset => 'Geen offset';
	@override String get letterbox => 'Letterbox';
	@override String get fillScreen => 'Vul scherm';
	@override String get stretch => 'Uitrekken';
	@override String get lockRotation => 'Vergrendel rotatie';
	@override String get unlockRotation => 'Ontgrendel rotatie';
	@override String get timerActive => 'Timer actief';
	@override String get playbackRateNormal => 'Normaal';
	@override String sleepTimerActive({required Object remaining}) => 'Actief (${remaining})';
	@override String playbackWillPauseIn({required Object duration}) => 'Afspelen wordt gepauzeerd over ${duration}';
	@override String get sleepTimerEndOfVideo => 'Einde van huidige video';
	@override String get sleepTimerStopAtHeader => 'Stoppen bij';
	@override String get sleepTimerDurationHeader => 'Timer';
	@override String get playbackWillPauseAtEnd => 'Afspelen wordt gepauzeerd aan het einde van deze video';
	@override String get stillWatching => 'Kijk je nog?';
	@override String pausingIn({required Object seconds}) => 'Pauze over ${seconds}s';
	@override String get continueWatching => 'Doorgaan';
	@override String get autoPlayNext => 'Automatisch volgende afspelen';
	@override String get playNext => 'Volgende afspelen';
	@override String get nextEpisode => 'Volgende aflevering';
	@override String get skipIntro => 'Intro overslaan';
	@override String get skipCredits => 'Aftiteling overslaan';
	@override String get playButton => 'Afspelen';
	@override String get pauseButton => 'Pauzeren';
	@override String seekBackwardButton({required Object seconds}) => 'Terugspoelen ${seconds} seconden';
	@override String seekForwardButton({required Object seconds}) => 'Vooruitspoelen ${seconds} seconden';
	@override String get previousButton => 'Vorige aflevering';
	@override String get nextButton => 'Volgende aflevering';
	@override String get previousChapterButton => 'Vorig hoofdstuk';
	@override String get nextChapterButton => 'Volgend hoofdstuk';
	@override String get muteButton => 'Dempen';
	@override String get unmuteButton => 'Dempen opheffen';
	@override String get settingsButton => 'Afspeelinstellingen';
	@override String get tracksButton => 'Audio en ondertitels';
	@override late final _TranslationsVideoControlsTracksPanelNl tracksPanel = _TranslationsVideoControlsTracksPanelNl._(_root);
	@override String get chaptersButton => 'Hoofdstukken';
	@override String get versionsButton => 'Videoversies';
	@override String get versionQualityButton => 'Versie en kwaliteit';
	@override String get versionColumnHeader => 'Versie';
	@override String get qualityColumnHeader => 'Kwaliteit';
	@override String get qualityOriginal => 'Origineel';
	@override String qualityPresetLabel({required Object resolution, required Object bitrate}) => '${resolution}p ${bitrate} Mbps';
	@override String qualityBandwidthEstimate({required Object bitrate}) => '~${bitrate} Mbps';
	@override String get transcodeUnavailableFallback => 'Transcoderen niet beschikbaar — originele kwaliteit wordt afgespeeld';
	@override String get pipButton => 'Beeld-in-beeld modus';
	@override String get aspectRatioButton => 'Beeldverhouding';
	@override String get ambientLighting => 'Omgevingsverlichting';
	@override String get ambientIntensitySubtle => 'Subtiel';
	@override String get ambientIntensityBalanced => 'Evenwichtig';
	@override String get ambientIntensityBright => 'Fel';
	@override late final _TranslationsVideoControlsTvPanelNl tvPanel = _TranslationsVideoControlsTvPanelNl._(_root);
	@override String get fullscreenButton => 'Volledig scherm activeren';
	@override String get exitFullscreenButton => 'Volledig scherm verlaten';
	@override String get alwaysOnTopButton => 'Altijd bovenop';
	@override String get rotationLockButton => 'Rotatievergrendeling';
	@override String get lockScreen => 'Vergrendel scherm';
	@override String get screenLockButton => 'Schermvergrendeling';
	@override String get longPressToUnlock => 'Lang indrukken om te ontgrendelen';
	@override String get timelineSlider => 'Videotijdlijn';
	@override String get volumeSlider => 'Volumeniveau';
	@override String get volumeHandledByDevice => 'Volume wordt tijdens doorvoer door je audioapparaat geregeld';
	@override String endsAt({required Object time}) => 'Eindigt om ${time}';
	@override String get pipActive => 'Afspelen in beeld-in-beeld';
	@override String get pipFailed => 'Beeld-in-beeld kon niet worden gestart';
	@override String get screenshotSaved => 'Schermafbeelding opgeslagen';
	@override String zoomPercent({required Object percent}) => 'Zoom ${percent}%';
	@override late final _TranslationsVideoControlsPipErrorsNl pipErrors = _TranslationsVideoControlsPipErrorsNl._(_root);
	@override String get chapters => 'Hoofdstukken';
	@override String get noChaptersAvailable => 'Geen hoofdstukken beschikbaar';
	@override String get queue => 'Wachtrij';
	@override String get noQueueItems => 'Geen items in de wachtrij';
	@override String get searchSubtitles => 'Ondertitels zoeken';
	@override String get language => 'Taal';
	@override String get noSubtitlesFound => 'Geen ondertitels gevonden';
	@override String get downloadedSubtitle => 'Gedownload';
	@override String get noSubtitlesAvailable => 'Geen ondertitels beschikbaar';
	@override String get noAudioTracksAvailable => 'Geen audiotracks beschikbaar';
	@override String get noTracksAvailable => 'Geen tracks beschikbaar';
	@override String get subtitleDownloaded => 'Ondertitel gedownload';
	@override String get subtitleDownloadFailed => 'Ondertitel downloaden mislukt';
	@override String get searchLanguages => 'Talen zoeken...';
	@override String get airplayButton => 'AirPlay';
	@override String get forcedTrackSuffix => '(Geforceerd)';
}

// Path: userStatus
class _TranslationsUserStatusNl extends TranslationsUserStatusEn {
	_TranslationsUserStatusNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get admin => 'Beheerder';
	@override String get restricted => 'Beperkt';
	@override String get protected => 'Beschermd';
	@override String get current => 'HUIDIG';
}

// Path: messages
class _TranslationsMessagesNl extends TranslationsMessagesEn {
	_TranslationsMessagesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get markedAsWatched => 'Gemarkeerd als gekeken';
	@override String get markedAsUnwatched => 'Gemarkeerd als ongekeken';
	@override String get markedAsWatchedOffline => 'Gemarkeerd als gekeken (sync wanneer online)';
	@override String get markedAsUnwatchedOffline => 'Gemarkeerd als ongekeken (sync wanneer online)';
	@override String autoRemovedWatchedDownload({required Object title}) => 'Automatisch verwijderd: ${title}';
	@override String get removedFromContinueWatching => 'Verwijderd uit Verder kijken';
	@override String get hiddenFromContinueWatching => 'Verborgen uit Verder kijken';
	@override String get errorLoading => 'Fout';
	@override String get fileInfoNotAvailable => 'Bestand informatie niet beschikbaar';
	@override String get errorLoadingFileInfo => 'Fout bij laden bestand info';
	@override String get errorLoadingSeries => 'Fout bij laden serie';
	@override String get musicNotSupported => 'Muziek afspelen wordt nog niet ondersteund';
	@override String get noDescriptionAvailable => 'Geen beschrijving beschikbaar';
	@override String get noProfilesAvailable => 'Geen profielen beschikbaar';
	@override String get contactAdminForProfiles => 'Neem contact op met je serverbeheerder om profielen toe te voegen';
	@override String get unableToDetermineLibrarySection => 'Kan bibliotheeksectie voor dit item niet bepalen';
	@override String get logsCleared => 'Logs gewist';
	@override String get logsCopied => 'Logs gekopieerd naar klembord';
	@override String get noLogsAvailable => 'Geen logs beschikbaar';
	@override String libraryScanning({required Object title}) => 'Scannen "${title}"...';
	@override String libraryScanStarted({required Object title}) => 'Bibliotheek scan gestart voor "${title}"';
	@override String get libraryScanFailed => 'Kon bibliotheek niet scannen';
	@override String metadataRefreshing({required Object title}) => 'Metadata vernieuwen voor "${title}"...';
	@override String metadataRefreshStarted({required Object title}) => 'Metadata vernieuwen gestart voor "${title}"';
	@override String get metadataRefreshFailed => 'Kon metadata niet vernieuwen';
	@override String get logoutConfirm => 'Weet je zeker dat je wilt uitloggen?';
	@override String get noSeasonsFound => 'Geen seizoenen gevonden';
	@override String get seasonsLoadFailed => 'Kan seizoenen niet laden';
	@override String get noEpisodesFound => 'Geen afleveringen gevonden in eerste seizoen';
	@override String get noEpisodesFoundGeneral => 'Geen afleveringen gevonden';
	@override String get episodesLoadFailed => 'Kan afleveringen niet laden';
	@override String get noResultsFound => 'Geen resultaten gevonden';
	@override String sleepTimerSet({required Object label}) => 'Slaap timer ingesteld voor ${label}';
	@override String get noItemsAvailable => 'Geen items beschikbaar';
	@override String get failedToCreatePlayQueueNoItems => 'Kan afspeelwachtrij niet maken - geen items';
	@override String failedPlayback({required Object action}) => 'Afspelen van ${action} mislukt';
	@override String get switchingToCompatiblePlayer => 'Overschakelen naar compatibele speler...';
	@override String get serverLimitTitle => 'Afspelen mislukt';
	@override String get serverLimitBody => 'Serverfout (HTTP 500). Waarschijnlijk weigerde een bandbreedte-/transcodeerlimiet deze sessie. Vraag de eigenaar dit aan te passen.';
	@override String deviceLimitBody({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: 'Op deze server kan ${n} toestel tegelijk kijken met dit account, en dat aantal is nu bereikt. Stop of sluit de speler op een ander toestel en probeer het opnieuw.',
		other: 'Op deze server kunnen ${n} toestellen tegelijk kijken met dit account, en dat aantal is nu bereikt. Stop of sluit de speler op een ander toestel en probeer het opnieuw.',
	);
	@override String get deviceLimitBodyUnknown => 'Op deze server kijken nu zoveel toestellen met dit account als is toegestaan. Stop of sluit de speler op een ander toestel en probeer het opnieuw.';
	@override String get streamLostBody => 'De server geeft deze video niet langer aan dit toestel. Probeer het opnieuw om verder te kijken waar je was.';
	@override String get logsUploaded => 'Logs geüpload';
	@override String get logsUploadFailed => 'Uploaden van logs mislukt';
	@override String get logsUploadTooLarge => 'Het logbestand is te groot om te uploaden. Wis het log, reproduceer het probleem en upload opnieuw.';
	@override String logsUploadRateLimited({required Object seconds}) => 'Te snel na de vorige upload. Probeer het over ${seconds} seconden opnieuw.';
	@override String logsUploadRefused({required Object status}) => 'De logserver heeft de upload geweigerd (HTTP ${status}).';
	@override String logsUploadServerError({required Object status}) => 'Er ging iets mis bij de logserver (HTTP ${status}). Probeer het later opnieuw.';
	@override String get logsUploadNetworkError => 'Kon de logserver niet bereiken. Controleer je verbinding en probeer het opnieuw.';
	@override String get logId => 'Log-ID';
	@override String get dvdNotSupported => 'Dvd-schijven worden op dit apparaat niet ondersteund.';
	@override String get discNotSupported => 'Dit schijfformaat wordt op dit apparaat niet ondersteund.';
}

// Path: subtitlingStyling
class _TranslationsSubtitlingStylingNl extends TranslationsSubtitlingStylingEn {
	_TranslationsSubtitlingStylingNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get text => 'Tekst';
	@override String get border => 'Rand';
	@override String get background => 'Achtergrond';
	@override String get fontSize => 'Lettergrootte';
	@override String get textColor => 'Tekstkleur';
	@override String get borderSize => 'Rand grootte';
	@override String get borderColor => 'Randkleur';
	@override String get backgroundOpacity => 'Achtergrond transparantie';
	@override String get backgroundColor => 'Achtergrondkleur';
	@override String get position => 'Positie';
	@override String get assOverride => 'ASS-overschrijving';
	@override String get bold => 'Vet';
	@override String get italic => 'Cursief';
	@override String get renderResolution => 'Renderresolutie';
	@override String get renderResolutionScreen => 'Schermresolutie';
	@override String get renderResolutionVideo => 'Videoresolutie';
}

// Path: mpvConfig
class _TranslationsMpvConfigNl extends TranslationsMpvConfigEn {
	_TranslationsMpvConfigNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Geavanceerde MPV-configuratie';
	@override String get description => 'Geavanceerde videospeler-instellingen';
	@override String get presets => 'Voorinstellingen';
	@override String get noPresets => 'Geen opgeslagen voorinstellingen';
	@override String get saveAsPreset => 'Opslaan als voorinstelling...';
	@override String get presetName => 'Naam voorinstelling';
	@override String get presetNameHint => 'Voer een naam in voor deze voorinstelling';
	@override String get loadPreset => 'Laden';
	@override String get deletePreset => 'Verwijderen';
	@override String get presetSaved => 'Voorinstelling opgeslagen';
	@override String get presetLoaded => 'Voorinstelling geladen';
	@override String get presetDeleted => 'Voorinstelling verwijderd';
	@override String get confirmDeletePreset => 'Weet je zeker dat je deze voorinstelling wilt verwijderen?';
	@override String get configPlaceholder => 'gpu-api=vulkan\nhwdec=auto\n# comment';
}

// Path: dialog
class _TranslationsDialogNl extends TranslationsDialogEn {
	_TranslationsDialogNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get confirmAction => 'Bevestig actie';
}

// Path: profiles
class _TranslationsProfilesNl extends TranslationsProfilesEn {
	_TranslationsProfilesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get addPleyaProfile => 'Pleya-profiel toevoegen';
	@override String get switchingProfile => 'Profiel wisselen…';
	@override String get deleteThisProfileTitle => 'Dit profiel verwijderen?';
	@override String deleteThisProfileMessage({required Object displayName}) => 'Verwijder ${displayName}. Verbindingen blijven ongewijzigd.';
	@override String get active => 'Actief';
	@override String get manage => 'Beheren';
	@override String get delete => 'Verwijderen';
	@override String get signOut => 'Afmelden';
	@override String get signOutPlexTitle => 'Afmelden bij Plex?';
	@override String signOutPlexMessage({required Object displayName}) => '${displayName} en alle Plex Home-gebruikers verwijderen? Je kunt altijd opnieuw inloggen. Downloads van dit account blijven op dit toestel staan en nemen ruimte in.';
	@override String get signedOutPlex => 'Afgemeld bij Plex.';
	@override String get signOutFailed => 'Afmelden mislukt.';
	@override String get sectionTitle => 'Profielen';
	@override String get summarySingle => 'Voeg profielen toe om beheerde gebruikers en lokale identiteiten te combineren';
	@override String summaryMultiple({required Object count}) => '${count} profielen';
	@override String get removeConnectionTitle => 'Verbinding verwijderen?';
	@override String removeConnectionMessage({required Object displayName, required Object connectionLabel}) => 'Verwijder ${displayName}s toegang tot ${connectionLabel}. Andere profielen behouden die.';
	@override String get deleteProfileTitle => 'Profiel verwijderen?';
	@override String deleteProfileMessage({required Object displayName}) => 'Verwijder ${displayName} en de verbindingen. Servers blijven beschikbaar.';
	@override String get profileNameLabel => 'Profielnaam';
	@override String get pinProtectionLabel => 'PIN-beveiliging';
	@override String get pinManagedByPlex => 'PIN wordt beheerd door Plex. Bewerk op plex.tv.';
	@override String get noPinSetEditOnPlex => 'Geen PIN ingesteld. Bewerk de Home-gebruiker op plex.tv om er één te vereisen.';
	@override String get setPin => 'PIN instellen';
	@override String get setPinTitle => 'PIN instellen';
	@override String get confirmPinTitle => 'PIN bevestigen';
	@override String get pinSet => 'PIN ingesteld';
	@override String get changePin => 'Wijzigen';
	@override String get removePin => 'Verwijderen';
	@override String get connectionsLabel => 'Verbindingen';
	@override String get add => 'Toevoegen';
	@override String get deleteProfileButton => 'Profiel verwijderen';
	@override String get noConnectionsHint => 'Geen verbindingen — voeg er één toe om dit profiel te gebruiken.';
	@override String get noConnections => 'Geen verbindingen';
	@override String get plexHomeAccount => 'Plex Home-account';
	@override String get connectionDefault => 'Standaard';
	@override String connectionAs({required Object displayName}) => 'als ${displayName}';
	@override String get makeDefault => 'Als standaard instellen';
	@override String get removeConnection => 'Verwijderen';
	@override String get profileRenamed => 'Profiel hernoemd.';
	@override String borrowAddTo({required Object displayName}) => 'Toevoegen aan ${displayName}';
	@override String get borrowExplain => 'Leen de verbinding van een ander profiel. PIN-beveiligde profielen vereisen een PIN.';
	@override String get borrowEmpty => 'Nog niets te lenen.';
	@override String get borrowEmptySubtitle => 'Verbind Plex of Jellyfin eerst met een ander profiel.';
	@override String borrowFromProfile({required Object displayName}) => 'Van ${displayName}';
	@override String get borrowConnectionBorrowed => 'Verbinding geleend.';
	@override String get borrowFailed => 'Kan verbinding niet lenen.';
	@override String get incorrectPin => 'Onjuiste PIN.';
	@override String get plexPinNeedsInternet => 'Deze pincode is alleen met internet te controleren. Probeer het opnieuw als je online bent.';
	@override String get plexSignInExpiredTitle => 'Plex-aanmelding verlopen';
	@override String plexSignInExpiredMessage({required Object account}) => 'Plex accepteert de aanmelding van ${account} niet meer. Meld je opnieuw aan bij dat account en kies daarna je profiel.';
	@override String plexSignInAgainAs({required Object account}) => 'Meld je aan bij ${account}.';
	@override String plexSignInOtherAccount({required Object account}) => 'Meld je aan met het account dat hier al gekoppeld is: ${account}. Er is niets gewijzigd.';
	@override String tooManyPinAttempts({required Object seconds}) => 'Te veel pogingen. Probeer het over ${seconds} seconden opnieuw.';
	@override String get incorrectPinTryAgain => 'Onjuiste PIN. Probeer het opnieuw.';
	@override String get sourceProfileMissingParentAccount => 'Het bronprofiel mist het bovenliggende account.';
	@override String get failedToVerifyPin => 'Kan PIN niet verifiëren.';
	@override String get newProfile => 'Nieuw profiel';
	@override String get profileNameHint => 'bijv. Gasten, Kinderen, Woonkamer';
	@override String get pinProtectionOptional => 'PIN-beveiliging (optioneel)';
	@override String get pinExplain => '4-cijferige PIN vereist om profielen te wisselen.';
	@override String get continueButton => 'Doorgaan';
	@override String get pinsDontMatch => 'PIN-codes komen niet overeen';
	@override String get initializeServicesFailed => 'Kan profielservices niet initialiseren';
}

// Path: connections
class _TranslationsConnectionsNl extends TranslationsConnectionsEn {
	_TranslationsConnectionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get sectionTitle => 'Verbindingen';
	@override String get addConnection => 'Verbinding toevoegen';
	@override String get addConnectionSubtitleNoProfile => 'Meld je aan met Plex of verbind een Jellyfin-server';
	@override String addConnectionSubtitleScoped({required Object displayName}) => 'Toevoegen aan ${displayName}: Plex, Jellyfin of een andere profielverbinding';
	@override String sessionExpiredOne({required Object name}) => 'Sessie verlopen voor ${name}';
	@override String sessionExpiredMany({required Object count}) => 'Sessie verlopen voor ${count} servers';
	@override String get signInAgain => 'Opnieuw aanmelden';
	@override String get editJellyfinTitle => 'Jellyfin-verbinding bewerken';
	@override String get editEmbyTitle => 'Emby-verbinding bewerken';
	@override String editJellyfinIntro({required Object serverName}) => 'Voeg URL\'s voor ${serverName} toe of verwijder ze. Pleya gebruikt de bereikbare URL met de laagste latentie.';
	@override String get localSources => 'Bronnen op dit apparaat';
	@override String get removeSource => 'Bron verwijderen';
	@override String removeSourceConfirm({required Object name}) => '"${name}" verwijderen van dit apparaat? Gedownloade items blijven staan.';
	@override String get pleyaServers => 'Pleya Servers';
	@override String get disconnectServer => 'Verbinding verbreken';
	@override String disconnectServerConfirm({required Object name}) => 'Verbinding met "${name}" verbreken? De aanmelding voor deze server wordt van dit apparaat verwijderd. Gedownloade items blijven staan.';
	@override String get reauthRequired => 'Opnieuw aanmelden vereist';
}

// Path: discover
class _TranslationsDiscoverNl extends TranslationsDiscoverEn {
	_TranslationsDiscoverNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get discussions => 'Discussies';
	@override String seasonBadge({required Object number}) => 'S${number}';
	@override String commentLikes({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '${n} like',
		other: '${n} likes',
	);
	@override String get moreActions => 'Meer acties';
	@override String get audioStream => 'Audiostream';
	@override String get subtitlesRow => 'Ondertitels';
	@override String get manageTitle => 'Beheren';
	@override String get title => 'Ontdekken';
	@override String get forYou => 'Voor jou';
	@override String get switchProfile => 'Wissel van profiel';
	@override String get noContentAvailable => 'Geen inhoud beschikbaar';
	@override String get addMediaToLibraries => 'Voeg wat media toe aan je bibliotheken';
	@override String get continueWatching => 'Verder kijken';
	@override String continueWatchingIn({required Object library}) => 'Verder kijken in ${library}';
	@override String get nextUp => 'Volgende';
	@override String nextUpIn({required Object library}) => 'Volgende in ${library}';
	@override String get recentlyAdded => 'Recent toegevoegd';
	@override String get recentlyReleased => 'Recent uitgebracht';
	@override String recentlyAddedIn({required Object library}) => 'Recent toegevoegd in ${library}';
	@override String playEpisode({required Object season, required Object episode}) => 'S${season}E${episode}';
	@override String get overview => 'Overzicht';
	@override String get readMore => 'Meer lezen';
	@override String get readMoreSemantic => 'Volledig overzicht lezen';
	@override String get cast => 'Acteurs';
	@override String episodeCountWatched({required Object count, required Object watched}) => '${count} afleveringen · ${watched} bekeken';
	@override String get extras => 'Trailers & Extra\'s';
	@override String get studio => 'Studio';
	@override String get rating => 'Leeftijd';
	@override String get movie => 'Film';
	@override String get watched => 'Bekeken';
	@override String get tvShow => 'TV Serie';
	@override String minutesLeft({required Object minutes}) => '${minutes} min over';
	@override String get nextEpisodeStatus => 'Volgende aflevering';
	@override String get newEpisodeStatus => 'Nieuwe aflevering';
	@override String get newSeasonStatus => 'Nieuw seizoen';
	@override String get cwSectionResumeShows => 'Series hervatten';
	@override String get cwSectionResumeMovies => 'Films hervatten';
	@override String get cwSectionNextEpisodes => 'Volgende afleveringen';
	@override String get cwSectionStale => 'Eerder begonnen';
	@override String get hiddenItems => 'Verborgen items';
	@override String get restoreHidden => 'Herstellen';
	@override String get hiddenItemsHint => 'Alleen op dit apparaat verborgen. Herstellen zet een titel terug in Verder kijken.';
	@override late final _TranslationsDiscoverWatchedAgoNl watchedAgo = _TranslationsDiscoverWatchedAgoNl._(_root);
	@override String get moreLikeThis => 'Meer zoals dit';
	@override String becauseYouWatched({required Object title}) => 'Omdat je ${title} gekeken hebt';
	@override String becauseYouAreWatching({required Object title}) => 'Omdat je ${title} kijkt';
	@override String get latestShows => 'Recent toegevoegde series';
	@override String get topRated => 'Hoogst gewaardeerd';
	@override String get somethingDifferent => 'Eens iets anders';
	@override String get topPicksForYou => 'Aanbevolen voor jou';
	@override String becauseYouLike({required Object genre}) => 'Omdat je van ${genre} houdt';
	@override String moreWithActor({required Object name}) => 'Meer met ${name}';
	@override String moreFromDirector({required Object name}) => 'Meer van ${name}';
	@override String get hiddenGems => 'Verborgen parels';
	@override String watchedBy({required Object names}) => 'Bekeken door ${names}';
	@override String get watchedByYou => 'Jij';
	@override String get watchedByAnd => 'en';
	@override String watchedByOthers({required Object count}) => '${count} anderen';
	@override String statsPlays({required Object count}) => '${count} keer afgespeeld';
	@override String statsViewers({required Object count}) => 'door ${count} mensen';
	@override String statsWatchTime({required Object duration}) => '${duration} bekeken';
	@override String statsRecent({required Object count}) => '${count} in de laatste 30 dagen';
	@override String watchingSeriesBy({required Object names}) => 'Kijken deze serie: ${names}';
	@override String activityBy({required Object names}) => 'Activiteit van ${names}';
	@override String get activityByYou => 'jou';
	@override String activityPlays({required Object count}) => '${count}× afgespeeld';
	@override String activityViewers({required Object count}) => '${count} kijkers';
	@override String activityOwnProgress({required Object season, required Object episode}) => 'Jij bent bij S${season} A${episode}';
	@override String get techSubtitles => 'Ondertiteling';
	@override String techEpisode({required Object season, required Object episode}) => 'Volgende aflevering · S${season} A${episode}';
	@override String seasonsHeading({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 seizoen',
		other: '${n} seizoenen',
	);
	@override String seasonEpisodes({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 aflevering',
		other: '${n} afleveringen',
	);
	@override String seasonEpisodesLeft({required Object count}) => '${count} nog te zien';
	@override String trackScopeMovie({required Object title}) => '${title} · geldt voor deze film';
	@override String trackScopeSeries({required Object title}) => '${title} · voor deze serie';
	@override String get trackChoiceNote => 'Je keuze wordt onthouden en gebruikt als je op Hervatten of Afspelen drukt.';
	@override String get trackChoiceNoteOnce => 'Wordt niet onthouden. Geldt als je vanaf deze pagina afspeelt; je profieltaal gaat voor.';
	@override String get scoreRtCritics => 'Rotten Tomatoes, critici';
	@override String get scoreRtAudience => 'Rotten Tomatoes, publiek';
	@override String get scoreCommunity => 'Communityscore';
	@override String get castAndCrew => 'Cast & Crew';
	@override String get ratingsAndReviews => 'Ratings & Reviews';
	@override String get seriesTab => 'Serie';
	@override String episodeBadge({required Object number}) => 'A${number}';
	@override String directedBy({required Object names}) => 'Geregisseerd door ${names}';
	@override String get trailer => 'Trailer';
	@override String get extra => 'Extra';
	@override String get reviews => 'Recensies';
	@override String get reviewOpenSource => 'Lees bij de bron';
}

// Path: mobileDetail
class _TranslationsMobileDetailNl extends TranslationsMobileDetailEn {
	_TranslationsMobileDetailNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get similarTab => 'Vergelijkbaar';
	@override String get extrasTab => 'Extra\'s';
}

// Path: errors
class _TranslationsErrorsNl extends TranslationsErrorsEn {
	_TranslationsErrorsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get searchFailed => 'Zoeken mislukt';
	@override String connectionTimeout({required Object context}) => 'Verbinding time-out tijdens laden ${context}';
	@override String get connectionFailed => 'Kan geen verbinding maken met mediaserver';
	@override String failedToLoad({required Object context}) => 'Kon ${context} niet laden';
	@override String get noClientAvailable => 'Geen client beschikbaar';
	@override String get authenticationFailed => 'Authenticatie mislukt';
	@override String get couldNotLaunchUrl => 'Kon auth URL niet openen';
	@override String get pleaseEnterToken => 'Voer een token in';
	@override String get invalidToken => 'Ongeldig token';
	@override String get failedToVerifyToken => 'Kon token niet verifiëren';
	@override String failedToSwitchProfile({required Object displayName}) => 'Kon niet wisselen naar ${displayName}';
	@override String failedToDeleteProfile({required Object displayName}) => 'Kon ${displayName} niet verwijderen';
	@override String get failedToRate => 'Beoordeling kon niet worden bijgewerkt';
	@override String get somethingWentWrongTryAgain => 'Er ging iets mis. Probeer het opnieuw.';
	@override String couldNotLoad({required Object context}) => 'Kon ${context} niet laden. Probeer het opnieuw.';
}

// Path: notices
class _TranslationsNoticesNl extends TranslationsNoticesEn {
	_TranslationsNoticesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get serverSilentTitle => 'De server antwoordt nog niet';
	@override String get serverSilentWaitingTitle => 'Wachten op de server';
	@override String get serverSilentFromStartBody => 'De gekozen server is nog stil. Bij Nu afspelen kan Pleya een andere server gebruiken.';
	@override String get serverSilentBody => 'Pleya weet nog niet waar je gebleven was. Bij Nu afspelen kun je een nieuwere kijkplek van een ander toestel kwijtraken.';
	@override String get serverSilentKeepWaiting => 'Blijf wachten';
	@override String get serverSilentPlayNow => 'Nu afspelen';
	@override String get connectionTimeoutTitle => 'Verbinding verlopen';
	@override String connectionTimeoutBody({required Object context}) => '${context} reageerde niet op tijd';
	@override String get connectionFailedTitle => 'Kan niet verbinden';
	@override String connectionFailedBody({required Object serverName}) => '${serverName} reageert niet';
	@override String couldNotLoadTitle({required Object context}) => 'Kon ${context} niet laden';
	@override String get genericErrorTitle => 'Er ging iets mis';
	@override String get authFailedTitle => 'Aanmelden mislukt';
	@override String get playbackStartingTitle => 'Afspelen starten';
	@override String get playbackStoppedTitle => 'Afspelen gestopt';
	@override String get playbackFileUnavailableTitle => 'Bestand niet beschikbaar';
	@override String get playbackFileUnavailableBody => 'De server kan niet bij het videobestand. Kijk of de schijf of map waar het op staat nog aangesloten is.';
	@override String get playbackSegmentUnavailableBody => 'Dit deel van de video is nu niet beschikbaar';
	@override String get playbackConnectionLostBody => 'Verbinding met de server verloren';
	@override String get playbackCodecUnsupportedBody => 'Dit bestandsformaat wordt niet ondersteund op dit toestel';
	@override String get playbackServerErrorBody => 'De server liep vast tijdens het transcoderen';
}

// Path: libraries
class _TranslationsLibrariesNl extends TranslationsLibrariesEn {
	_TranslationsLibrariesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get cinemaReorderHint => 'Select: oppakken/neerzetten · ↑↓: verplaatsen · Menu: klaar';
	@override String get cinemaVisible => 'Zichtbaar';
	@override String get cinemaHidden => 'Verborgen in dit profiel';
	@override String get cinemaOptionsHint => 'Select voor bibliotheekopties';
	@override String get cinemaSummaryTitle => 'Eén bibliotheek.';
	@override String get cinemaSummaryHint => 'Alle mogelijkheden bij Select.';
	@override String get alphabetScrubber => 'Alfabetisch bladeren';
	@override String get title => 'Bibliotheken';
	@override String get fallbackTitle => 'Bibliotheek';
	@override String itemCount({required Object count}) => '${count} items';
	@override String get oneItem => '1 item';
	@override String get scanLibraryFiles => 'Scan bibliotheek bestanden';
	@override String get scanLibrary => 'Scan bibliotheek';
	@override String get analyze => 'Analyseren';
	@override String get analyzeLibrary => 'Analyseer bibliotheek';
	@override String get refreshMetadata => 'Vernieuw metadata';
	@override String get emptyTrash => 'Prullenbak legen';
	@override String emptyingTrash({required Object title}) => 'Prullenbak legen voor "${title}"...';
	@override String trashEmptied({required Object title}) => 'Prullenbak geleegd voor "${title}"';
	@override String get failedToEmptyTrash => 'Kon prullenbak niet legen';
	@override String analyzing({required Object title}) => 'Analyseren "${title}"...';
	@override String analysisStarted({required Object title}) => 'Analyse gestart voor "${title}"';
	@override String get failedToAnalyze => 'Kon bibliotheek niet analyseren';
	@override String get failedToRefreshMetadata => 'Kon metadata niet vernieuwen';
	@override String get failedToScan => 'Kon bibliotheek niet scannen';
	@override String get noLibrariesFound => 'Geen bibliotheken gevonden';
	@override String get allLibrariesHidden => 'Alle bibliotheken zijn verborgen';
	@override String hiddenLibrariesCount({required Object count}) => 'Verborgen bibliotheken (${count})';
	@override String get thisLibraryIsEmpty => 'Deze bibliotheek is leeg';
	@override String get all => 'Alles';
	@override String get clearAll => 'Alles wissen';
	@override String scanLibraryConfirm({required Object title}) => 'Weet je zeker dat je "${title}" wilt scannen?';
	@override String nextScheduledScan({required Object time}) => 'Volgende geplande scan: ${time}.';
	@override String analyzeLibraryConfirm({required Object title}) => 'Weet je zeker dat je "${title}" wilt analyseren?';
	@override String refreshMetadataConfirm({required Object title}) => 'Weet je zeker dat je metadata wilt vernieuwen voor "${title}"?';
	@override String emptyTrashConfirm({required Object title}) => 'Weet je zeker dat je de prullenbak wilt legen voor "${title}"?';
	@override String get manageLibraries => 'Beheer bibliotheken';
	@override String get sort => 'Sorteren';
	@override String get sortBy => 'Sorteren op';
	@override String get filterBy => 'Filteren op';
	@override String get filters => 'Filters';
	@override String get confirmActionMessage => 'Weet je zeker dat je deze actie wilt uitvoeren?';
	@override String get showLibrary => 'Toon bibliotheek';
	@override String get hideLibrary => 'Verberg bibliotheek';
	@override String get libraryOptions => 'Bibliotheek opties';
	@override String get content => 'bibliotheekinhoud';
	@override String get selectLibrary => 'Bibliotheek kiezen';
	@override String get openInAllMovies => 'Openen in Alle films';
	@override String get openInAllSeries => 'Openen in Alle series';
	@override String get openInCatalogSubtitle => 'met deze bron als filter';
	@override String get refreshAllLibraries => 'Alles vernieuwen';
	@override String get reorder => 'Ordenen';
	@override String get reorderIntro => 'Gebruik de pijltoetsen om de volgorde te wijzigen. Dit geldt voor de kiezer en voor Home.';
	@override String filtersWithCount({required Object count}) => 'Filters (${count})';
	@override String get noRecommendations => 'Geen aanbevelingen beschikbaar';
	@override String get noCollections => 'Geen collecties in deze bibliotheek';
	@override String get noFoldersFound => 'Geen mappen gevonden';
	@override String get folders => 'mappen';
	@override late final _TranslationsLibrariesTabsNl tabs = _TranslationsLibrariesTabsNl._(_root);
	@override late final _TranslationsLibrariesGroupingsNl groupings = _TranslationsLibrariesGroupingsNl._(_root);
	@override late final _TranslationsLibrariesFilterCategoriesNl filterCategories = _TranslationsLibrariesFilterCategoriesNl._(_root);
	@override late final _TranslationsLibrariesSortLabelsNl sortLabels = _TranslationsLibrariesSortLabelsNl._(_root);
}

// Path: about
class _TranslationsAboutNl extends TranslationsAboutEn {
	_TranslationsAboutNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Over';
	@override String get openSourceLicenses => 'Open Source licenties';
	@override String versionLabel({required Object version}) => 'Versie ${version}';
	@override String get appDescription => 'Een mooie Plex- en Jellyfin-client voor Flutter';
	@override String get viewLicensesDescription => 'Bekijk licenties van third-party bibliotheken';
	@override String get sourceCode => 'Broncode';
	@override String get sourceCodeDescription => 'Bijbehorende broncode van deze build (GPL-3.0)';
	@override String get basedOnPlezy => 'Gebaseerd op Plezy';
	@override String get upstreamProject => 'Upstream-project';
	@override String get privacyPolicy => 'Privacybeleid';
	@override String get licence => 'Licentie';
	@override String get sources => 'Bronnen';
	@override String get tmdbSource => 'TMDB: leeftijdsclassificatie, genres, cast, score, streamingdiensten, trending en vergelijkbare titels voor Big P, en beschrijvingen, genres, kijkwijzers en afbeeldingen van titels op een Pleya Server.';
	@override String get tmdbAttribution => 'This product uses the TMDB API but is not endorsed or certified by TMDB.';
	@override String get wikidataSource => 'Wikidata (CC0): leeftijdsclassificatie (MPA) van films voor Big P.';
	@override String get tvmazeSource => 'TVmaze (CC BY-SA): genres, speelduur en score van series voor Big P.';
	@override String get traktSource => 'Trakt: leeftijdsclassificatie, genres, speelduur en score voor Big P.';
}

// Path: serverSelection
class _TranslationsServerSelectionNl extends TranslationsServerSelectionEn {
	_TranslationsServerSelectionNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get allServerConnectionsFailed => 'Kon met geen enkele server verbinden. Controleer je netwerk.';
	@override String noServersFoundForAccount({required Object username, required Object email}) => 'Geen servers gevonden voor ${username} (${email})';
	@override String get noServersFoundTitle => 'Geen mediaservers gevonden';
	@override String get noServersFoundDescription => 'Je Plex-account heeft nog geen toegang tot servers. Vraag de server-eigenaar om zijn bibliotheek met je te delen, of verbind in plaats daarvan een Jellyfin-server.';
	@override String get noServersFoundTryJellyfin => 'Verbind een Jellyfin-server';
	@override String get noServersFoundRetryPlex => 'Probeer een ander Plex-account';
	@override String get failedToLoadServers => 'Kon servers niet laden';
	@override String get failedToLoadServersDescription => 'Er ging iets mis bij het laden van je servers. Controleer je internetverbinding en probeer opnieuw.';
	@override String get networkErrorTitle => 'Kan de server niet bereiken';
	@override String get networkErrorDescription => 'Pleya kon geen verbinding maken met internet. Controleer je netwerk en probeer opnieuw.';
}

// Path: hubDetail
class _TranslationsHubDetailNl extends TranslationsHubDetailEn {
	_TranslationsHubDetailNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Titel';
	@override String get releaseYear => 'Uitgavejaar';
	@override String get dateAdded => 'Datum toegevoegd';
	@override String get rating => 'Beoordeling';
	@override String get noItemsFound => 'Geen items gevonden';
}

// Path: logs
class _TranslationsLogsNl extends TranslationsLogsEn {
	_TranslationsLogsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get clearLogs => 'Wis logs';
	@override String get copyLogs => 'Kopieer logs';
	@override String get uploadLogs => 'Logs uploaden';
	@override String get refreshLogs => 'Verversen';
	@override String get levelFilter => 'Niveau';
	@override String get levelAll => 'Alles';
	@override String get levelWarnings => 'Waarschuwingen';
	@override String get levelErrors => 'Fouten';
	@override String get noMatchingLogs => 'Geen regels op dit niveau';
	@override String lineCount({required Object shown, required Object total}) => '${shown} van ${total} regels';
}

// Path: licenses
class _TranslationsLicensesNl extends TranslationsLicensesEn {
	_TranslationsLicensesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get relatedPackages => 'Gerelateerde pakketten';
	@override String get license => 'Licentie';
	@override String licenseNumber({required Object number}) => 'Licentie ${number}';
	@override String licensesCount({required Object count}) => '${count} licenties';
}

// Path: navigation
class _TranslationsNavigationNl extends TranslationsNavigationEn {
	_TranslationsNavigationNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get libraries => 'Media';
	@override String get downloads => 'Downloads';
	@override String get liveTv => 'Live TV';
	@override String get watchlist => 'Kijklijst';
	@override String get myPleya => 'Mijn Pleya';
}

// Path: watchlist
class _TranslationsWatchlistNl extends TranslationsWatchlistEn {
	_TranslationsWatchlistNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Kijklijst';
	@override String get seeAll => 'Alles bekijken';
	@override String get empty => 'Nog niets op je kijklijst';
	@override String get emptyBody => 'Titels die je in Plex toevoegt of als Jellyfin-favoriet markeert, verschijnen hier.';
	@override String get emptyFiltered => 'Geen titels binnen dit filter';
	@override String get retry => 'Opnieuw proberen';
	@override String get notAvailable => 'Niet beschikbaar';
	@override String get checking => 'Controleren';
	@override String get notFoundOnServers => 'Niet gevonden op je gekoppelde mediaservers';
	@override String get coverageIncomplete => 'Een deel van je mediaservers was niet bereikbaar. Deze titel staat er misschien al.';
	@override String get remove => 'Uit kijklijst verwijderen';
	@override String get add => 'Aan kijklijst toevoegen';
	@override String get added => 'Toegevoegd aan kijklijst';
	@override String get removed => 'Verwijderd uit kijklijst';
	@override String get addFailed => 'Kon je kijklijst niet bijwerken';
	@override String get partiallyFailed => 'Alleen uit een deel van de lijsten verwijderd. Je kijklijst is opnieuw geladen.';
	@override String get offlineRejected => 'Je hebt verbinding nodig om je kijklijst te wijzigen';
	@override String get filterAll => 'Alles';
	@override String get filterMovies => 'Films';
	@override String get filterShows => 'Series';
	@override String get filterAvailable => 'Beschikbaar';
	@override String get sortRecentlyAdded => 'Recent toegevoegd';
	@override String get sortTitle => 'Titel';
	@override String get sortYear => 'Jaar';
	@override String emptyFilteredBody({required Object count}) => 'Je kijklijst heeft ${count} titels, maar geen enkele die binnen dit filter valt.';
	@override String get coverageIncompleteList => 'Eén server was niet bereikbaar, dus deze lijst is mogelijk niet compleet.';
	@override late final _TranslationsWatchlistRailNl rail = _TranslationsWatchlistRailNl._(_root);
}

// Path: myPleya
class _TranslationsMyPleyaNl extends TranslationsMyPleyaEn {
	_TranslationsMyPleyaNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Mijn Pleya';
	@override String downloadsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 download',
		other: '{n} downloads',
	);
	@override String get seeAll => 'Bekijk alles';
	@override String get librariesSubtitle => 'Films, series en eigen bronnen';
	@override String get downloadsSubtitle => 'Offline beschikbaar';
	@override String get requestsSubtitle => 'Je aanvragen en status';
	@override String get bigPSubtitle => 'Vraag, ontdek en vind sneller.';
	@override String serversOnline({required Object count}) => '${count} online';
	@override String get activitySubtitle => 'Wie kijkt er nu?';
	@override String get watchTogether => 'Samen kijken';
	@override String get watchTogetherSubtitle => 'Samen afspelen';
	@override String get settingsSubtitle => 'Alles naar jouw voorkeur';
	@override String get aboutSubtitle => 'Versie en informatie';
	@override String get logsSubtitle => 'Diagnose en hulp';
	@override String librariesCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 bibliotheek',
		other: '${n} bibliotheken',
	);
	@override String collectionsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 collectie',
		other: '${n} collecties',
	);
	@override String playlistsCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 lijst',
		other: '${n} lijsten',
	);
}

// Path: liveTv
class _TranslationsLiveTvNl extends TranslationsLiveTvEn {
	_TranslationsLiveTvNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get serverNotAvailable => 'Live TV-server is niet beschikbaar.';
	@override String get serverNotConnected => 'Live TV-server is niet verbonden.';
	@override String get title => 'Live TV';
	@override String get guide => 'Gids';
	@override String get noChannels => 'Geen zenders beschikbaar';
	@override String get noDvr => 'Geen DVR geconfigureerd op een server';
	@override String get noPrograms => 'Geen programmagegevens beschikbaar';
	@override String get liveStreamFailed => 'Livestream mislukt';
	@override String get unknownProgram => 'Onbekend programma';
	@override String get unknownHub => 'Onbekend';
	@override String get unknownError => 'Onbekende fout';
	@override String channelNumber({required Object number}) => 'Kanaal ${number}';
	@override String get unknownChannel => 'Onbekend kanaal';
	@override String get live => 'LIVE';
	@override String get reloadGuide => 'Gids herladen';
	@override String get now => 'Nu';
	@override String get today => 'Vandaag';
	@override String get tomorrow => 'Morgen';
	@override String startsInMinutes({required Object minutes}) => 'Begint over ${minutes} min';
	@override String dayAtTime({required Object day, required Object time}) => '${day} om ${time}';
	@override String get midnight => 'Middernacht';
	@override String get overnight => 'Nacht';
	@override String get morning => 'Ochtend';
	@override String get daytime => 'Overdag';
	@override String get evening => 'Avond';
	@override String get lateNight => 'Late avond';
	@override String get whatsOn => 'Nu op TV';
	@override String get watchChannel => 'Kanaal bekijken';
	@override String get favorites => 'Favorieten';
	@override String get reorderFavorites => 'Favorieten herordenen';
	@override String get favoritesSaveFailed => 'Kon je favoriete kanalen niet opslaan';
	@override String get joinSession => 'Deelnemen aan lopende sessie';
	@override String watchFromStart({required Object minutes}) => 'Kijk vanaf het begin (${minutes} min geleden)';
	@override String get watchLive => 'Live kijken';
	@override String get goToLive => 'Ga naar live';
	@override String get record => 'Opnemen';
	@override String get recordEpisode => 'Aflevering opnemen';
	@override String get recordSeries => 'Serie opnemen';
	@override String get recordOptions => 'Opnameopties';
	@override String get recordings => 'Opnames';
	@override String get scheduledRecordings => 'Gepland';
	@override String get recordingRules => 'Opnameregels';
	@override String get noScheduledRecordings => 'Geen geplande opnames';
	@override String get noRecordingRules => 'Nog geen opnameregels';
	@override String get manageRecording => 'Opname beheren';
	@override String get cancelRecording => 'Opname annuleren';
	@override String get cancelRecordingTitle => 'Deze opname annuleren?';
	@override String cancelRecordingMessage({required Object title}) => '${title} wordt niet meer opgenomen.';
	@override String channelCount({required Object count}) => '${count} zenders';
	@override String get deleteRule => 'Regel verwijderen';
	@override String get oneChannel => 'één zender';
	@override String get deleteRuleTitle => 'Opnameregel verwijderen?';
	@override String deleteRuleMessage({required Object title}) => 'Toekomstige afleveringen van ${title} worden niet opgenomen.';
	@override String get recordingScheduled => 'Opname gepland';
	@override String get alreadyScheduled => 'Dit programma is al gepland';
	@override String get dvrAdminRequired => 'DVR-instellingen vereisen een beheerdersaccount';
	@override String get recordingsReadOnly => 'Dit is een geleende verbinding: opnames kun je bekijken, niet wijzigen.';
	@override String get recordingFailed => 'Kon opname niet plannen';
	@override String get recordingTargetMissing => 'Kon opnamebibliotheek niet bepalen';
	@override String get recordNotAvailable => 'Opname niet beschikbaar voor dit programma';
	@override String get recordingCancelled => 'Opname geannuleerd';
	@override String get recordingRuleDeleted => 'Opnameregel verwijderd';
	@override String get processRecordingRules => 'Regels opnieuw evalueren';
	@override String get loadingRecordings => 'Opnames laden...';
	@override String get recordingInProgress => 'Nu aan het opnemen';
	@override String recordingsCount({required Object count}) => '${count} gepland';
	@override String get editRule => 'Regel bewerken';
	@override String get editRuleAction => 'Bewerken';
	@override String get recordingRuleUpdated => 'Opnameregel bijgewerkt';
	@override String get guideReloadRequested => 'Gids-vernieuwing aangevraagd';
	@override String get rulesProcessRequested => 'Regel-herevaluatie aangevraagd';
	@override String get recordShow => 'Programma opnemen';
}

// Path: collections
class _TranslationsCollectionsNl extends TranslationsCollectionsEn {
	_TranslationsCollectionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Collecties';
	@override String get collection => 'Collectie';
	@override String get empty => 'Collectie is leeg';
	@override String get emptyBody => 'Voeg titels toe aan deze collectie om ze hier te zien.';
	@override String get inThisCollection => 'In deze collectie';
	@override String get unknownLibrarySection => 'Kan niet verwijderen: onbekende bibliotheeksectie';
	@override String get deleteCollection => 'Collectie verwijderen';
	@override String deleteConfirm({required Object title}) => '"${title}" verwijderen? Dit kan niet ongedaan worden gemaakt.';
	@override String get deleted => 'Collectie verwijderd';
	@override String get deleteFailed => 'Collectie verwijderen mislukt';
	@override String get deleteFailedWithError => 'Collectie verwijderen mislukt';
	@override String get failedToLoadItems => 'Collectie-items laden mislukt';
	@override String get selectCollection => 'Selecteer collectie';
	@override String get collectionName => 'Collectienaam';
	@override String get enterCollectionName => 'Voer collectienaam in';
	@override String get addedToCollection => 'Toegevoegd aan collectie';
	@override String get errorAddingToCollection => 'Fout bij toevoegen aan collectie';
	@override String get created => 'Collectie gemaakt';
	@override String get removeFromCollection => 'Verwijderen uit collectie';
	@override String removeFromCollectionConfirm({required Object title}) => '"${title}" uit deze collectie verwijderen?';
	@override String get removedFromCollection => 'Uit collectie verwijderd';
	@override String get removeFromCollectionFailed => 'Verwijderen uit collectie mislukt';
	@override String get removeFromCollectionError => 'Fout bij verwijderen uit collectie';
	@override String get searchCollections => 'Collecties zoeken...';
}

// Path: playlists
class _TranslationsPlaylistsNl extends TranslationsPlaylistsEn {
	_TranslationsPlaylistsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Afspeellijsten';
	@override String get playlist => 'Afspeellijst';
	@override String get noPlaylists => 'Geen afspeellijsten gevonden';
	@override String get create => 'Afspeellijst maken';
	@override String get playlistName => 'Naam afspeellijst';
	@override String get enterPlaylistName => 'Voer naam afspeellijst in';
	@override String get delete => 'Afspeellijst verwijderen';
	@override String get removeItem => 'Verwijderen uit afspeellijst';
	@override String get smartPlaylist => 'Slimme afspeellijst';
	@override String itemCount({required Object count}) => '${count} items';
	@override String get oneItem => '1 item';
	@override String get emptyPlaylist => 'Deze afspeellijst is leeg';
	@override String get deleteConfirm => 'Afspeellijst verwijderen?';
	@override String deleteMessage({required Object name}) => 'Weet je zeker dat je "${name}" wilt verwijderen?';
	@override String get created => 'Afspeellijst gemaakt';
	@override String get deleted => 'Afspeellijst verwijderd';
	@override String get itemAdded => 'Toegevoegd aan afspeellijst';
	@override String get itemRemoved => 'Verwijderd uit afspeellijst';
	@override String get selectPlaylist => 'Selecteer afspeellijst';
	@override String get errorCreating => 'Fout bij maken afspeellijst';
	@override String get errorDeleting => 'Fout bij verwijderen afspeellijst';
	@override String get errorLoading => 'Fout bij laden afspeellijsten';
	@override String get errorAdding => 'Fout bij toevoegen aan afspeellijst';
	@override String get errorReordering => 'Fout bij herschikken van afspeellijstitem';
	@override String get changedElsewhere => 'Deze afspeellijst is ergens anders gewijzigd. Hij is opnieuw geladen, dus verplaats het item nog een keer.';
	@override String get errorRemoving => 'Fout bij verwijderen uit afspeellijst';
}

// Path: watchTogether
class _TranslationsWatchTogetherNl extends TranslationsWatchTogetherEn {
	_TranslationsWatchTogetherNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Samen Kijken';
	@override String get description => 'Kijk synchroon met vrienden en familie';
	@override String get createSession => 'Sessie Maken';
	@override String get creating => 'Maken...';
	@override String get joinSession => 'Sessie Deelnemen';
	@override String get joining => 'Deelnemen...';
	@override String get controlMode => 'Controlemodus';
	@override String get controlModeQuestion => 'Wie kan het afspelen bedienen?';
	@override String get hostOnly => 'Alleen Host';
	@override String get anyone => 'Iedereen';
	@override String get hostingSession => 'Sessie Hosten';
	@override String get inSession => 'In Sessie';
	@override String get sessionCode => 'Sessiecode';
	@override String get hostControlsPlayback => 'Host bedient het afspelen';
	@override String get anyoneCanControl => 'Iedereen kan het afspelen bedienen';
	@override String get hostControls => 'Host bedient';
	@override String get anyoneControls => 'Iedereen bedient';
	@override String get participants => 'Deelnemers';
	@override String get host => 'Host';
	@override String get hostBadge => 'HOST';
	@override String get youAreHost => 'Jij bent de host';
	@override String get watchingWithOthers => 'Kijken met anderen';
	@override String get endSession => 'Sessie Beëindigen';
	@override String get leaveSession => 'Sessie Verlaten';
	@override String get endSessionQuestion => 'Sessie Beëindigen?';
	@override String get leaveSessionQuestion => 'Sessie Verlaten?';
	@override String get endSessionConfirm => 'Dit beëindigt de sessie voor alle deelnemers.';
	@override String get leaveSessionConfirm => 'Je wordt uit de sessie verwijderd.';
	@override String get endSessionConfirmOverlay => 'Dit beëindigt de kijksessie voor alle deelnemers.';
	@override String get leaveSessionConfirmOverlay => 'Je wordt losgekoppeld van de kijksessie.';
	@override String get end => 'Beëindigen';
	@override String get leave => 'Verlaten';
	@override String get syncing => 'Synchroniseren...';
	@override String get joinWatchSession => 'Kijksessie Deelnemen';
	@override String get enterCodeHint => 'Voer 5-teken code in';
	@override String get pasteFromClipboard => 'Plakken van klembord';
	@override String get pleaseEnterCode => 'Voer een sessiecode in';
	@override String get codeMustBe5Chars => 'Sessiecode moet 5 tekens zijn';
	@override String get joinInstructions => 'Voer de sessiecode van de host in om deel te nemen.';
	@override String get failedToCreate => 'Sessie maken mislukt';
	@override String get failedToJoin => 'Sessie deelnemen mislukt';
	@override String get sessionCodeCopied => 'Sessiecode gekopieerd naar klembord';
	@override String get relayUnreachable => 'Relay-server onbereikbaar. ISP-blokkering kan Watch Together verhinderen.';
	@override String get reconnectingToHost => 'Opnieuw verbinden met host...';
	@override String get currentPlayback => 'Huidige weergave';
	@override String get joinCurrentPlayback => 'Deelnemen aan huidige weergave';
	@override String get joinCurrentPlaybackDescription => 'Ga terug naar wat de host nu kijkt';
	@override String get failedToOpenCurrentPlayback => 'Huidige weergave kon niet worden geopend';
	@override String participantJoined({required Object name}) => '${name} is toegetreden';
	@override String participantLeft({required Object name}) => '${name} heeft de sessie verlaten';
	@override String participantPaused({required Object name}) => '${name} heeft gepauzeerd';
	@override String participantResumed({required Object name}) => '${name} heeft hervat';
	@override String participantSeeked({required Object name}) => '${name} heeft gespoeld';
	@override String participantBuffering({required Object name}) => '${name} is aan het bufferen';
	@override String participantNeedsUpdate({required Object name}) => '${name} gebruikt een oudere app-versie — synchronisatie niet beschikbaar';
	@override String resumingWithout({required Object name}) => 'Doorgaan zonder ${name}';
	@override String get waitingForParticipants => 'Wachten tot anderen geladen zijn...';
	@override String waitingForName({required Object name}) => 'Wachten op ${name}...';
	@override String get recentRooms => 'Recente kamers';
	@override String get renameRoom => 'Kamer hernoemen';
	@override String get removeRoom => 'Verwijderen';
	@override String get guestSwitchUnavailable => 'Kon niet schakelen — server niet beschikbaar voor synchronisatie';
	@override String get guestSwitchFailed => 'Kon niet schakelen — inhoud niet gevonden op deze server';
	@override String get createSessionHint => 'Nodig anderen uit met een code';
	@override String get joinSessionHint => 'Voer de code van je gastheer in';
	@override String get noRecentRooms => 'Nog geen sessies';
	@override String get noRecentRoomsHint => 'Een sessie die je maakt of waaraan je deelneemt verschijnt hier';
}

// Path: downloads
class _TranslationsDownloadsNl extends TranslationsDownloadsEn {
	_TranslationsDownloadsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Downloads';
	@override String get downloadAction => 'Downloaden';
	@override String get manage => 'Beheren';
	@override String get tvShows => 'Series';
	@override String get movies => 'Films';
	@override String get noDownloads => 'Nog geen downloads';
	@override String get noDownloadsDescription => 'Gedownloade content verschijnt hier voor offline weergave';
	@override String get downloadNow => 'Downloaden';
	@override String get deleteDownload => 'Download verwijderen';
	@override String get retryDownload => 'Download opnieuw proberen';
	@override String get downloadQueued => 'Download in wachtrij';
	@override String get waitingForNetwork => 'Wachten op netwerk';
	@override String get downloadResumed => 'Download hervat';
	@override String get serverErrorBitrate => 'Serverfout: bestand overschrijdt mogelijk de externe bitrate-limiet';
	@override String get storageFull => 'Onvoldoende opslagruimte op dit apparaat';
	@override String episodesQueued({required Object count}) => '${count} afleveringen in wachtrij voor download';
	@override String get downloadDeleted => 'Download verwijderd';
	@override String deleteConfirm({required Object title}) => '"${title}" van dit apparaat verwijderen?';
	@override String get cancelledDownloadTitle => 'Geannuleerde download';
	@override String get cancelledDownloadMessage => 'Deze download is geannuleerd. Wat wil je doen?';
	@override String get allEpisodesAlreadyDownloaded => 'Alle afleveringen zijn al gedownload';
	@override String get resumeDownload => 'Download hervatten';
	@override String get cancelledDownload => 'Geannuleerde download';
	@override String syncingFile({required Object file, required Object status}) => '${file} (${status} synchroniseren)';
	@override String downloadedFileClickToComplete({required Object file}) => '${file} gedownload — klik om te voltooien';
	@override String get partialDownloadClickToComplete => 'Gedeeltelijk gedownload — klik om te voltooien';
	@override String get deleting => 'Verwijderen...';
	@override String deletingWithProgress({required Object title, required Object current, required Object total}) => 'Verwijderen van ${title}... (${current} van ${total})';
	@override String get queuedTooltip => 'In wachtrij';
	@override String queuedFilesTooltip({required Object files}) => 'In wachtrij: ${files}';
	@override String get downloadingTooltip => 'Downloaden...';
	@override String downloadingFilesTooltip({required Object files}) => 'Downloaden ${files}';
	@override String get noDownloadsTree => 'Geen downloads';
	@override String get pauseAll => 'Alles pauzeren';
	@override String get resumeAll => 'Alles hervatten';
	@override String get deleteAll => 'Alles verwijderen';
	@override String get selectVersion => 'Versie selecteren';
	@override String get allEpisodes => 'Alle afleveringen';
	@override String get unwatchedOnly => 'Alleen onbekeken';
	@override String nextNUnwatched({required Object count}) => 'Volgende ${count} onbekeken';
	@override String get customAmount => 'Aangepast aantal...';
	@override String get includeSpecials => 'Specials opnemen';
	@override String get howManyEpisodes => 'Hoeveel afleveringen?';
	@override String itemsQueued({required Object count}) => '${count} items in downloadwachtrij';
	@override String get keepSynced => 'Gesynchroniseerd houden';
	@override String get downloadOnce => 'Eenmalig downloaden';
	@override String keepNUnwatched({required Object count}) => '${count} onbekeken behouden';
	@override String get editSyncRule => 'Synchronisatieregel bewerken';
	@override String get removeSyncRule => 'Synchronisatieregel verwijderen';
	@override String removeSyncRuleConfirm({required Object title}) => 'Synchronisatie van "${title}" stoppen? Gedownloade afleveringen worden behouden.';
	@override String syncRuleCreated({required Object count}) => 'Synchronisatieregel aangemaakt — ${count} onbekeken afleveringen behouden';
	@override String get syncRuleUpdated => 'Synchronisatieregel bijgewerkt';
	@override String get syncRuleRemoved => 'Synchronisatieregel verwijderd';
	@override String syncedNewEpisodes({required Object count, required Object title}) => '${count} nieuwe afleveringen gesynchroniseerd voor ${title}';
	@override String syncedNewEpisodesAcrossShows({required Object count, required Object shows}) => '${count} nieuwe afleveringen gesynchroniseerd voor ${shows} series';
	@override String get activeSyncRules => 'Synchronisatieregels';
	@override String get noSyncRules => 'Geen synchronisatieregels';
	@override String get manageSyncRule => 'Synchronisatie beheren';
	@override String get editEpisodeCount => 'Aantal afleveringen';
	@override String get editSyncFilter => 'Synchronisatiefilter';
	@override String get syncAllItems => 'Alle items synchroniseren';
	@override String get syncUnwatchedItems => 'Ongekeken items synchroniseren';
	@override String syncRuleServerContext({required Object server, required Object status}) => 'Server: ${server} • ${status}';
	@override String get syncRuleAvailable => 'Beschikbaar';
	@override String get syncRuleOffline => 'Offline';
	@override String get syncRuleSignInRequired => 'Inloggen vereist';
	@override String get syncRuleNotAvailableForProfile => 'Niet beschikbaar voor huidig profiel';
	@override String get syncRuleUnknownServer => 'Onbekende server';
	@override String get syncRuleListCreated => 'Synchronisatieregel aangemaakt';
}

// Path: shaders
class _TranslationsShadersNl extends TranslationsShadersEn {
	_TranslationsShadersNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Shaders';
	@override String get noShaderDescription => 'Geen videoverbetering';
	@override String get nvscalerDescription => 'NVIDIA-beeldschaling voor scherpere video';
	@override String get artcnnVariantNeutral => 'Neutraal';
	@override String get artcnnVariantDenoise => 'Ruisonderdrukking';
	@override String get artcnnVariantDenoiseSharpen => 'Ruisonderdrukking + verscherpen';
	@override String get qualityFast => 'Snel';
	@override String get qualityHQ => 'Hoge kwaliteit';
	@override String get mode => 'Modus';
	@override String get importShader => 'Shader importeren';
	@override String get customShaderDescription => 'Aangepaste GLSL-shader';
	@override String get shaderImported => 'Shader geïmporteerd';
	@override String get shaderImportFailed => 'Shader importeren mislukt';
	@override String get deleteShader => 'Shader verwijderen';
	@override String deleteShaderConfirm({required Object name}) => '"${name}" verwijderen?';
}

// Path: companionRemote
class _TranslationsCompanionRemoteNl extends TranslationsCompanionRemoteEn {
	_TranslationsCompanionRemoteNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Afstandsbediening';
	@override String get myPleyaSubtitle => 'Bedien een tv of computer';
	@override String connectedTo({required Object name}) => 'Verbonden met ${name}';
	@override String get unknownDevice => 'Onbekend apparaat';
	@override late final _TranslationsCompanionRemoteSessionNl session = _TranslationsCompanionRemoteSessionNl._(_root);
	@override late final _TranslationsCompanionRemotePairingNl pairing = _TranslationsCompanionRemotePairingNl._(_root);
	@override late final _TranslationsCompanionRemoteRemoteNl remote = _TranslationsCompanionRemoteRemoteNl._(_root);
	@override late final _TranslationsCompanionRemoteErrorsNl errors = _TranslationsCompanionRemoteErrorsNl._(_root);
}

// Path: videoSettings
class _TranslationsVideoSettingsNl extends TranslationsVideoSettingsEn {
	_TranslationsVideoSettingsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get playbackSpeed => 'Afspeelsnelheid';
	@override String get zoom => 'Zoom';
	@override String get sleepTimer => 'Slaaptimer';
	@override String get audioSync => 'Audiovertraging';
	@override String get subtitleSync => 'Ondertitelvertraging';
	@override String get hdr => 'HDR';
	@override String get audioOutput => 'Audio-uitvoer';
	@override String get performanceOverlay => 'Prestatie-overlay';
	@override String get audioPassthrough => 'Audio-doorvoer';
	@override String get audioOutputTitle => 'Audio-uitvoer';
	@override late final _TranslationsVideoSettingsAudioOutputModesNl audioOutputModes = _TranslationsVideoSettingsAudioOutputModesNl._(_root);
	@override late final _TranslationsVideoSettingsAudioOutputDecisionsNl audioOutputDecisions = _TranslationsVideoSettingsAudioOutputDecisionsNl._(_root);
	@override late final _TranslationsVideoSettingsAudioOutputModeDescriptionsNl audioOutputModeDescriptions = _TranslationsVideoSettingsAudioOutputModeDescriptionsNl._(_root);
	@override late final _TranslationsVideoSettingsAudioOutputRenderingNl audioOutputRendering = _TranslationsVideoSettingsAudioOutputRenderingNl._(_root);
	@override String audioOutputNow({required Object mode}) => 'nu: ${mode}';
	@override String get audioNormalization => 'Volume normaliseren';
	@override String get audioNormalizationSuspended => 'Dolby-doorvoer loopt, dus audioverwerking staat uit. Je receiver bepaalt het niveau.';
	@override String get audioPriorityTitle => 'Prioriteit audiospoor';
	@override late final _TranslationsVideoSettingsAudioPrioritiesNl audioPriorities = _TranslationsVideoSettingsAudioPrioritiesNl._(_root);
	@override String get audioLevelVolume => 'Audio normaliseren';
	@override String get audioLevelVolumeDescription => 'Brengt elke titel op hetzelfde niveau als de rest van je tv';
	@override String get audioReduceLoudSounds => 'Harde geluiden dempen';
	@override String get audioReduceLoudSoundsDescription => 'Verkleint het verschil tussen dialoog en harde effecten';
	@override String get tryLowerQuality => 'Probeer lagere kwaliteit';
	@override String get audioPassthroughUnavailable => 'Deze uitgang accepteert geen Dolby-bitstream — overgeschakeld op gedecodeerd geluid.';
}

// Path: performanceOverlay
class _TranslationsPerformanceOverlayNl extends TranslationsPerformanceOverlayEn {
	_TranslationsPerformanceOverlayNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get color => 'Kleur';
	@override String get performance => 'Prestaties';
	@override String get buffer => 'Buffer';
	@override String get app => 'App';
	@override String get decoder => 'Decoder';
	@override String get rawDecoder => 'Raw decoder';
	@override String get tunneling => 'Tunneling';
	@override String get aspect => 'Verhouding';
	@override String get rotation => 'Rotatie';
	@override String get dvSource => 'DV-bron';
	@override String get dvPath => 'DV-pad';
	@override String get p7Conversion => 'P7-conv.';
	@override String get sampleRate => 'Samplefrequentie';
	@override String get audioDriver => 'Audiostuurprogramma';
	@override String get audioOutFormat => 'Uitvoerformaat';
	@override String get audioRequested => 'Gevraagd';
	@override String get audioActual => 'Werkelijk';
	@override String get audioMeasuring => 'meten…';
	@override String get audioBitstream => 'bitstream';
	@override String get audioFellBack => 'terugval';
	@override String get audioFilters => 'Filters';
	@override String get audioFiltersNone => 'geen';
	@override String get volume => 'Volume';
	@override String get pixelFormat => 'Pixelformaat';
	@override String get hwFormat => 'HW-formaat';
	@override String get matrix => 'Matrix';
	@override String get primaries => 'Primaire kleuren';
	@override String get transfer => 'Transfer';
	@override String get renderFps => 'Render-FPS';
	@override String get displayFps => 'Scherm-FPS';
	@override String get avSync => 'A/V-sync';
	@override String get dropped => 'Gedropt';
	@override String get dvRpus => 'DV RPU’s';
	@override String get dvRpuAverage => 'DV RPU gem.';
	@override String get dvSampleAverage => 'DV-sample gem.';
	@override String get maxLuma => 'Max luma';
	@override String get minLuma => 'Min luma';
	@override String get maxCll => 'MaxCLL';
	@override String get maxFall => 'MaxFALL';
	@override String get cacheUsed => 'Cache gebruikt';
	@override String get cacheLimit => 'Cachelimiet';
	@override String get speed => 'Snelheid';
	@override String get player => 'Speler';
	@override String get memory => 'Geheugen';
	@override String get uiFps => 'UI FPS';
}

// Path: externalPlayer
class _TranslationsExternalPlayerNl extends TranslationsExternalPlayerEn {
	_TranslationsExternalPlayerNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Externe speler';
	@override String get useExternalPlayer => 'Externe speler gebruiken';
	@override String get useExternalPlayerDescription => 'Open video\'s in een andere app';
	@override String get selectPlayer => 'Speler selecteren';
	@override String get customPlayers => 'Aangepaste spelers';
	@override String get systemDefault => 'Systeemstandaard';
	@override String get addCustomPlayer => 'Aangepaste speler toevoegen';
	@override String get playerName => 'Spelernaam';
	@override String get playerNameHint => 'Mijn speler';
	@override String get playerCommand => 'Commando';
	@override String get playerPackage => 'Pakketnaam';
	@override String get playerUrlScheme => 'URL-schema';
	@override String get off => 'Uit';
	@override String get launchFailed => 'Kan externe speler niet openen';
	@override String appNotInstalled({required Object name}) => '${name} is niet geïnstalleerd';
	@override String get playInExternalPlayer => 'Afspelen in externe speler';
}

// Path: metadataEdit
class _TranslationsMetadataEditNl extends TranslationsMetadataEditEn {
	_TranslationsMetadataEditNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get editMetadata => 'Bewerken...';
	@override String get screenTitle => 'Metadata bewerken';
	@override String get basicInfo => 'Basisinformatie';
	@override String get artwork => 'Artwork';
	@override String get advancedSettings => 'Geavanceerde instellingen';
	@override String get title => 'Titel';
	@override String get sortTitle => 'Sorteertitel';
	@override String get originalTitle => 'Oorspronkelijke titel';
	@override String get releaseDate => 'Releasedatum';
	@override String get contentRating => 'Leeftijdsclassificatie';
	@override String get studio => 'Studio';
	@override String get tagline => 'Tagline';
	@override String get summary => 'Samenvatting';
	@override String get poster => 'Poster';
	@override String get background => 'Achtergrond';
	@override String get logo => 'Logo';
	@override String get squareArt => 'Vierkante afbeelding';
	@override String get selectPoster => 'Poster selecteren';
	@override String get selectBackground => 'Achtergrond selecteren';
	@override String get selectLogo => 'Logo selecteren';
	@override String get selectSquareArt => 'Vierkante afbeelding selecteren';
	@override String get fromUrl => 'Vanaf URL';
	@override String get uploadFile => 'Bestand uploaden';
	@override String get enterImageUrl => 'Voer afbeeldings-URL in';
	@override String get imageUrl => 'Afbeeldings-URL';
	@override String get metadataUpdated => 'Metadata bijgewerkt';
	@override String get metadataUpdateFailed => 'Metadata bijwerken mislukt';
	@override String get artworkUpdated => 'Artwork bijgewerkt';
	@override String get artworkUpdateFailed => 'Artwork bijwerken mislukt';
	@override String get noArtworkAvailable => 'Geen artwork beschikbaar';
	@override String get notSet => 'Niet ingesteld';
	@override String get libraryDefault => 'Bibliotheekstandaard';
	@override String get accountDefault => 'Accountstandaard';
	@override String get seriesDefault => 'Seriestandaard';
	@override String get episodeSorting => 'Afleveringen sorteren';
	@override String get oldestFirst => 'Oudste eerst';
	@override String get newestFirst => 'Nieuwste eerst';
	@override String get keep => 'Bewaren';
	@override String get allEpisodes => 'Alle afleveringen';
	@override String latestEpisodes({required Object count}) => '${count} nieuwste afleveringen';
	@override String get latestEpisode => 'Nieuwste aflevering';
	@override String episodesAddedPastDays({required Object count}) => 'Afleveringen toegevoegd in de afgelopen ${count} dagen';
	@override String get deleteAfterPlaying => 'Afleveringen verwijderen na afspelen';
	@override String get never => 'Nooit';
	@override String get afterADay => 'Na een dag';
	@override String get afterAWeek => 'Na een week';
	@override String get afterAMonth => 'Na een maand';
	@override String get onNextRefresh => 'Bij volgende verversing';
	@override String get seasons => 'Seizoenen';
	@override String get show => 'Tonen';
	@override String get hide => 'Verbergen';
	@override String get episodeOrdering => 'Afleveringsvolgorde';
	@override String get tmdbAiring => 'The Movie Database (Uitgezonden)';
	@override String get tvdbAiring => 'TheTVDB (Uitgezonden)';
	@override String get tvdbAbsolute => 'TheTVDB (Absoluut)';
	@override String get metadataLanguage => 'Metadatataal';
	@override String get useOriginalTitle => 'Oorspronkelijke titel gebruiken';
	@override String get preferredAudioLanguage => 'Voorkeurstaal audio';
	@override String get preferredSubtitleLanguage => 'Voorkeurstaal ondertiteling';
	@override String get subtitleMode => 'Automatische ondertitelselectie';
	@override String get manuallySelected => 'Handmatig geselecteerd';
	@override String get shownWithForeignAudio => 'Weergeven bij anderstalig geluid';
	@override String get alwaysEnabled => 'Altijd ingeschakeld';
	@override String get tags => 'Tags';
	@override String get addTag => 'Tag toevoegen';
	@override String get genre => 'Genre';
	@override String get director => 'Regisseur';
	@override String get writer => 'Schrijver';
	@override String get producer => 'Producent';
	@override String get country => 'Land';
	@override String get collection => 'Collectie';
	@override String get label => 'Label';
	@override String get style => 'Stijl';
	@override String get mood => 'Stemming';
}

// Path: matchScreen
class _TranslationsMatchScreenNl extends TranslationsMatchScreenEn {
	_TranslationsMatchScreenNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get match => 'Koppelen...';
	@override String get fixMatch => 'Koppeling herstellen...';
	@override String get unmatch => 'Ontkoppelen';
	@override String get unmatchConfirm => 'Deze match wissen? Plex behandelt dit als niet-gematcht tot het opnieuw gematcht is.';
	@override String get unmatchSuccess => 'Item ontkoppeld';
	@override String get unmatchFailed => 'Kon item niet ontkoppelen';
	@override String get matchApplied => 'Koppeling toegepast';
	@override String get matchFailed => 'Koppeling kon niet worden toegepast';
	@override String get titleHint => 'Titel';
	@override String get yearHint => 'Jaar';
	@override String get search => 'Zoeken';
	@override String get noMatchesFound => 'Geen overeenkomsten gevonden';
}

// Path: serverTasks
class _TranslationsServerTasksNl extends TranslationsServerTasksEn {
	_TranslationsServerTasksNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Servertaken';
	@override String get failedToLoad => 'Taken konden niet worden geladen';
	@override String get noTasks => 'Geen actieve taken';
}

// Path: trakt
class _TranslationsTraktNl extends TranslationsTraktEn {
	_TranslationsTraktNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Trakt';
	@override String get connected => 'Verbonden';
	@override String connectedAs({required Object username}) => 'Verbonden als @${username}';
	@override String get disconnectConfirm => 'Trakt-account loskoppelen?';
	@override String get disconnectConfirmBody => 'Pleya stopt met gebeurtenissen naar Trakt sturen. Je kunt altijd opnieuw verbinden.';
	@override String get disconnectUnconfirmed => 'Losgekoppeld in Pleya, maar Trakt heeft dat niet bevestigd. Verwijder Pleya zo nodig in je Trakt-instellingen.';
	@override String get scrobble => 'Realtime scrobbling';
	@override String get scrobbleDescription => 'Verstuur play-, pauze- en stopgebeurtenissen tijdens afspelen naar Trakt.';
	@override String get watchedSync => 'Bekeken-status synchroniseren';
	@override String get watchedSyncDescription => 'Wanneer je items als bekeken markeert in Pleya, worden ze ook op Trakt gemarkeerd.';
	@override String get sendTitle => 'Je kijkgedrag naar Trakt sturen?';
	@override String get sendBody => 'Pleya stuurt afspeelgebeurtenissen en bekeken-markeringen alleen naar Trakt als je dat toestaat. Je kunt dit later wijzigen onder Trakt in Instellingen.';
	@override String get sendAllow => 'Toestaan';
	@override String get sendDecline => 'Nu niet';
}

// Path: trackers
class _TranslationsTrackersNl extends TranslationsTrackersEn {
	_TranslationsTrackersNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Trackers';
	@override String get hubSubtitle => 'Synchroniseer kijkvoortgang met Trakt en andere diensten.';
	@override String get notConnected => 'Niet verbonden';
	@override String connectedAs({required Object username}) => 'Verbonden als @${username}';
	@override String get scrobble => 'Voortgang automatisch volgen';
	@override String get scrobbleDescription => 'Werk je lijst bij wanneer je een aflevering of film afrondt.';
	@override String disconnectConfirm({required Object service}) => '${service} loskoppelen?';
	@override String disconnectConfirmBody({required Object service}) => 'Pleya stopt met ${service} bijwerken. Je kunt altijd opnieuw verbinden.';
	@override String connectFailed({required Object service}) => 'Kan niet verbinden met ${service}. Probeer opnieuw.';
	@override late final _TranslationsTrackersServicesNl services = _TranslationsTrackersServicesNl._(_root);
	@override late final _TranslationsTrackersDeviceCodeNl deviceCode = _TranslationsTrackersDeviceCodeNl._(_root);
	@override late final _TranslationsTrackersOauthProxyNl oauthProxy = _TranslationsTrackersOauthProxyNl._(_root);
	@override late final _TranslationsTrackersLibraryFilterNl libraryFilter = _TranslationsTrackersLibraryFilterNl._(_root);
}

// Path: addServer
class _TranslationsAddServerNl extends TranslationsAddServerEn {
	_TranslationsAddServerNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get addJellyfinTitle => 'Jellyfin-server toevoegen';
	@override String get serverUrls => 'Server-URL\'s';
	@override String get serverUrlsHelper => 'Meerdere URL\'s toegestaan, gescheiden door komma\'s.';
	@override String get findServer => 'Server zoeken';
	@override String get searchingLocalServers => 'Servers in je netwerk zoeken...';
	@override String get localServers => 'Servers in je netwerk';
	@override String get username => 'Gebruikersnaam';
	@override String get password => 'Wachtwoord';
	@override String get signIn => 'Inloggen';
	@override String get change => 'Wijzigen';
	@override String get required => 'Vereist';
	@override String get couldNotReachServer => 'Kon de server niet bereiken';
	@override String get signInFailed => 'Inloggen mislukt';
	@override String get quickConnectFailed => 'Quick Connect mislukt';
	@override String get addPlexTitle => 'Inloggen met Plex';
	@override String get pinExpired => 'De code is verlopen vóór het inloggen. Probeer het opnieuw.';
	@override String get duplicatePlexAccount => 'Al aangemeld bij Plex. Meld je af om van account te wisselen.';
	@override String get failedToRegisterAccount => 'Account registreren mislukt';
	@override String get enterJellyfinUrlError => 'Voer de URL van je Jellyfin-server in';
	@override String get enterEmbyUrlError => 'Voer de URL van je Emby-server in';
	@override String get addConnectionTitle => 'Verbinding toevoegen';
	@override String addConnectionTitleScoped({required Object name}) => 'Toevoegen aan ${name}';
	@override String get signInWithPlexCard => 'Inloggen met Plex';
	@override String get signInWithPlexCardSubtitle => 'Autoriseer dit apparaat. Gedeelde servers worden toegevoegd.';
	@override String get signInWithPlexCardSubtitleScoped => 'Autoriseer een Plex-account. Home-gebruikers worden profielen.';
	@override String get connectToJellyfinCard => 'Verbinden met Jellyfin';
	@override String get connectToJellyfinCardSubtitle => 'Voer je server-URL, gebruikersnaam en wachtwoord in.';
	@override String connectToJellyfinCardSubtitleScoped({required Object name}) => 'Log in op een Jellyfin-server. Wordt gekoppeld aan ${name}.';
	@override String get addEmbyTitle => 'Emby-server toevoegen';
	@override String get connectToEmbyCard => 'Verbinden met Emby';
	@override String connectToEmbyCardSubtitleScoped({required Object name}) => 'Log in op een Emby-server. Wordt gekoppeld aan ${name}.';
	@override String get connectToPleyaServerCard => 'Verbinden met Pleya Server';
	@override String get connectToPleyaServerCardSubtitle => 'Je eigen server. Voer het adres in om door te gaan.';
	@override String connectToPleyaServerCardSubtitleScoped({required Object name}) => 'Log in op een Pleya Server. Wordt gekoppeld aan ${name}.';
	@override String get addPleyaServerTitle => 'Pleya Server toevoegen';
	@override String get enterPleyaServerUrlError => 'Voer het adres van je Pleya Server in';
	@override String get pleyaServerAddressLabel => 'Serveradres';
	@override String get pleyaServerAddressHint => 'http://192.168.1.10:8832';
	@override String get pleyaServerFindServer => 'Doorgaan';
	@override String get pleyaServerChangeServer => 'Server wijzigen';
	@override String get pleyaServerSetupTitle => 'Eerste keer opstarten';
	@override String get pleyaServerSetupExplainer => 'Deze server heeft nog geen eigenaar. De installatiecode wordt bij de eerste start op de console getoond.';
	@override String get pleyaServerSetupCodeLabel => 'Installatiecode';
	@override String get pleyaServerCreateOwner => 'Eigenaar aanmaken';
	@override String get pleyaServerPasswordTooShort => 'Kies een wachtwoord van minimaal 8 tekens';
	@override String get pleyaServerNoPasswordMethod => 'Deze server accepteert geen inloggen met wachtwoord. Werk Pleya bij naar een versie die deze methode ondersteunt.';
	@override String get pleyaServerNotFound => 'Op dit adres antwoordt geen Pleya Server';
	@override String get pleyaServerOtherVersion => 'Deze server en deze app begrijpen elkaars versie niet. Werk beide bij en probeer het opnieuw.';
	@override String get pleyaServerOwnerExists => 'Deze server heeft al een eigenaar. Je logt in met de gegevens die je net invulde.';
	@override String get pleyaServerWrongCredentials => 'Die gebruikersnaam en dat wachtwoord komen niet overeen';
	@override String get pleyaServerSetupCodeInvalid => 'Die installatiecode is ongeldig of verlopen';
	@override String get pleyaServerTooManyAttempts => 'Te veel pogingen. Wacht even en probeer het opnieuw.';
	@override String pleyaServerTooManyAttemptsWait({required Object seconds}) => 'Te veel pogingen. Probeer het over ${seconds} s opnieuw.';
	@override String pleyaServerConnected({required Object name}) => 'Verbonden met ${name}';
	@override String get borrowFromAnotherProfile => 'Lenen van een ander profiel';
	@override String get borrowFromAnotherProfileSubtitle => 'Hergebruik de verbinding van een ander profiel. PIN-beveiligde profielen vereisen een PIN.';
}

// Path: addLocalFolder
class _TranslationsAddLocalFolderNl extends TranslationsAddLocalFolderEn {
	_TranslationsAddLocalFolderNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get cardTitle => 'Lokale Map';
	@override String get cardSubtitle => 'Blader door mediabestanden uit een map op je apparaat';
	@override String get title => 'Lokale Map Toevoegen';
	@override String get description => 'Selecteer een map op je apparaat met films of series. Pleya scant de mapstructuur en toont je media.';
	@override String get libraryType => 'Bibliotheektype';
	@override String get typeMovies => 'Films';
	@override String get typeTvShows => 'Series';
	@override String get typeMixed => 'Gemengd';
	@override String get directory => 'Map';
	@override String get chooseDirectory => 'Kies een map…';
	@override String get nameLabel => 'Weergavenaam';
	@override String get nameHint => 'bijv. Mijn Films';
	@override String get save => 'Map toevoegen';
	@override String get saveError => 'Lokale map toevoegen mislukt';
	@override String entriesFound({required Object count}) => '${count} items gevonden in map';
}

// Path: pleyaShare
class _TranslationsPleyaShareNl extends TranslationsPleyaShareEn {
	_TranslationsPleyaShareNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get cardTitle => 'Pleya Share';
	@override String get cardSubtitle => 'Verbind met een ander Pleya-apparaat dat media deelt';
	@override String get hostTitle => 'Mijn media delen';
	@override String get hostDescription => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Houd dit scherm open tijdens het delen.';
	@override String get hostDescriptionIos => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Delen blijft actief terwijl je apparaat vergrendeld is.';
	@override String get howItWorksTitle => 'Hoe Pleya Share werkt';
	@override String get howItWorksBody => 'Eén apparaat is de server: het deelt zijn lokale mappen. Andere Pleya-apparaten koppelen één keer met de QR-code of de 6-cijferige code en kunnen daarna bladeren, streamen en downloaden.\n\n• Op nieuwere apparaten (iOS 26+, de meeste Android-telefoons) vinden apparaten elkaar ook rechtstreeks via Wi-Fi Aware, zonder hotspot of router.\n• Werkt via wifi, een persoonlijke hotspot of een kabel: ethernet-adapters, of USB-C met USB-tethering ingeschakeld op de host (Android, of iPhone naar een computer). Rechtstreeks iPhone-naar-iPad via USB wordt niet ondersteund door iOS. Geen internet nodig.\n• Gekoppelde apparaten maken automatisch opnieuw verbinding — koppelen is maar één keer nodig.\n• Kijkvoortgang en artwork synchroniseren met je Plex- of Jellyfin-account indien beschikbaar.';
	@override String get hostToggle => 'Lokale mappen delen';
	@override String get noLocalFolders => 'Voeg eerst een lokale map toe — er is nog niets om te delen.';
	@override String get pairCodeLabel => 'Koppelcode';
	@override String get pairCodeHint => 'Voer deze code in op het andere apparaat. De code verandert na elke geslaagde koppeling.';
	@override String get regenerateCode => 'Nieuwe code';
	@override String get pairedDevices => 'Gekoppelde apparaten';
	@override String get noGuests => 'Nog geen apparaten gekoppeld';
	@override String get revokeGuest => 'Apparaat verwijderen';
	@override String get joinTitle => 'Verbinden met Pleya Share';
	@override String get joinDescription => 'Kies een host op je netwerk of voer het adres in, en typ daarna de 6-cijferige code die op dat apparaat staat.';
	@override String get hostsFound => 'Hosts op je netwerk';
	@override String get searching => 'Zoeken naar hosts…';
	@override String get noHostsFound => 'Geen hosts gevonden. Zet delen aan op het andere apparaat en controleer of beide op hetzelfde netwerk zitten.';
	@override String get refresh => 'Opnieuw zoeken';
	@override String get manualHost => 'Hostadres (IP)';
	@override String get codeLabel => '6-cijferige code';
	@override String get scanQr => 'QR-code scannen';
	@override String get scanQrHint => 'Richt de camera op de QR-code op het host-apparaat';
	@override String get cameraPermissionDenied => 'Camera-toegang is nodig om de QR-code te scannen.';
	@override String get connect => 'Verbinden';
	@override String get pairFailed => 'Koppelen mislukt. Controleer de code en probeer opnieuw.';
	@override String paired({required Object name}) => 'Verbonden met ${name}';
	@override String get pairUnreachable => 'Host niet bereikbaar. Controleer het adres en het netwerk.';
	@override String get addFolder => 'Lokale map toevoegen';
	@override String get notificationTitle => 'Media wordt gedeeld';
	@override String get notificationText => 'Andere Pleya-apparaten kunnen je lokale mappen streamen';
	@override String get hostDescriptionAndroid => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Delen blijft op de achtergrond draaien met een melding.';
	@override String get scanningSubnet => 'Netwerk scannen…';
}

// Path: seerr
class _TranslationsSeerrNl extends TranslationsSeerrEn {
	_TranslationsSeerrNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Aanvragen';
	@override String get hubSubtitle => 'Vraag films en series aan op je Jellyseerr- of Overseerr-server.';
	@override String get notConfigured => 'Niet ingesteld';
	@override String get serverUrl => 'Server-URL';
	@override String get serverUrlHint => 'https://aanvragen.voorbeeld.nl';
	@override String get authMode => 'Inlogmethode';
	@override String get authPlex => 'Inloggen met Plex';
	@override String get authPlexSubtitle => 'Met één tik via je bestaande Plex-login.';
	@override String get authLocal => 'E-mail en wachtwoord';
	@override String get authApiKey => 'API-sleutel';
	@override String get email => 'E-mail';
	@override String get password => 'Wachtwoord';
	@override String get apiKey => 'API-sleutel';
	@override String get apiKeyHint => 'Te vinden onder Instellingen → Algemeen op je server';
	@override String get adminAttributionNote => 'Met een API-sleutel komen aanvragen op naam van de beheerder. Log in met Plex om ze per gebruiker te registreren.';
	@override String get setupOnDesktopNote => 'Tip: dit is makkelijker in te stellen op je telefoon of computer.';
	@override String get testConnection => 'Verbinding testen';
	@override String get save => 'Opslaan';
	@override String get disconnect => 'Ontkoppelen';
	@override String get disconnectConfirm => 'Aanvraagserver ontkoppelen?';
	@override String get disconnectConfirmBody => 'Pleya stuurt geen aanvragen meer. Je kunt altijd opnieuw verbinden.';
	@override String connectedAs({required Object name}) => 'Ingelogd als ${name}';
	@override String serverVersion({required Object version}) => 'Serverversie ${version}';
	@override String get permissionAdmin => 'Beheerder';
	@override String get permissionManage => 'Mag aanvragen goedkeuren';
	@override String get permissionRequest => 'Mag aanvragen';
	@override String get request => 'Aanvragen';
	@override String get requested => 'Aangevraagd';
	@override String get requestAgain => 'Aanvragen';
	@override String get processing => 'Bezig';
	@override String get partiallyAvailable => 'Deels beschikbaar';
	@override String get available => 'Beschikbaar';
	@override String get alreadyRequested => 'Al aangevraagd';
	@override String get blocklisted => 'Geblokkeerd';
	@override String get pending => 'In afwachting';
	@override String get approved => 'Goedgekeurd';
	@override String get declined => 'Afgewezen';
	@override String get failed => 'Mislukt';
	@override String get completed => 'Afgerond';
	@override String requestConfirm({required Object title}) => '"${title}" aanvragen?';
	@override String get requestMovie => 'Film aanvragen';
	@override String get requestSuccess => 'Aangevraagd';
	@override String get requestFailed => 'Aanvragen mislukt. Probeer opnieuw.';
	@override String get selectSeasons => 'Seizoenen kiezen';
	@override String season({required Object number}) => 'Seizoen ${number}';
	@override String get allSeasons => 'Alle seizoenen';
	@override String seasonsRange({required Object range}) => 'Seizoenen ${range}';
	@override String seasonsCount({required Object count}) => '${count} seizoenen';
	@override String requestedBy({required Object name}) => 'Aangevraagd door ${name}';
	@override String get searchPlaceholder => 'Zoek een film of serie om aan te vragen';
	@override String get byStreamingService => 'Per streamingdienst';
	@override String get showAll => 'Alles tonen';
	@override String get fourK => 'In 4K aanvragen';
	@override String get fourKBadge => '4K';
	@override String percentMatch({required Object percent}) => '${percent}% match';
	@override String quotaRemaining({required Object remaining, required Object limit}) => 'Nog ${remaining} van ${limit} aanvragen';
	@override String get quotaUnlimited => 'Onbeperkt aanvragen';
	@override String get advancedOptions => 'Geavanceerde opties';
	@override String get server => 'Server';
	@override String get qualityProfile => 'Kwaliteitsprofiel';
	@override String get rootFolder => 'Hoofdmap';
	@override String get myRequests => 'Mijn aanvragen';
	@override String get allRequests => 'Alle aanvragen';
	@override String get filterAll => 'Alle';
	@override String get filterPending => 'In afwachting';
	@override String get filterApproved => 'Goedgekeurd';
	@override String get filterAvailable => 'Beschikbaar';
	@override String get filterMovies => 'Films';
	@override String get filterShows => 'Series';
	@override String get approve => 'Goedkeuren';
	@override String get decline => 'Afwijzen';
	@override String get edit => 'Bewerken';
	@override String get cancelRequest => 'Aanvraag annuleren';
	@override String get cancelRequestConfirm => 'Deze aanvraag annuleren?';
	@override String get discoverTitle => 'Ontdekken via Aanvragen';
	@override String get trending => 'Populair nu';
	@override String get popularMovies => 'Populaire films';
	@override String get popularTv => 'Populaire series';
	@override String get upcoming => 'Binnenkort';
	@override String get recommendations => 'Aanbevolen';
	@override String get cast => 'Cast';
	@override String get loadMore => 'Meer laden';
	@override String get searchOnSeerr => 'Niet in je bibliotheek? Zoek op Jellyseerr / Overseerr';
	@override String get searchOnSeerrShort => 'Zoeken via Aanvragen';
	@override String get noResults => 'Geen resultaten gevonden.';
	@override String get errorAuth => 'Inloggen mislukt. Controleer je gegevens.';
	@override String get errorForbidden => 'Je hebt hier geen rechten voor.';
	@override String get errorNetwork => 'Kan de server niet bereiken. Controleer de URL.';
	@override String get errorGeneric => 'Er ging iets mis. Probeer opnieuw.';
	@override String get kindMovie => 'Film';
	@override String get kindShow => 'Serie';
	@override String requestCount({required Object count}) => '${count} aanvragen';
	@override String get oneRequest => '1 aanvraag';
	@override String get railKind => 'Soort';
	@override String get railGenre => 'Genre';
	@override String get railStatus => 'Status';
	@override String get allGenres => 'Alle genres';
	@override String get filterDeclined => 'Afgewezen';
	@override String get discoverNow => 'Populair nu';
	@override String noRequestsInFilter({required Object status}) => 'Er staat op dit moment niets op ${status}.';
	@override String get noRequestsYet => 'Er is nog niets aangevraagd.';
	@override String get fourKNotAllowedMovie => '4K is voor films niet toegestaan op dit account.';
	@override String get fourKNotAllowedShow => '4K is voor series niet toegestaan op dit account.';
	@override String get quotaUnknown => 'Limiet onbekend. De server beslist bij het indienen.';
	@override String get quotaReached => 'Je limiet is bereikt. De server neemt nu geen nieuwe aanvraag aan.';
	@override String get noRequestRight => 'Dit profiel mag geen aanvragen indienen.';
	@override String get checkStatus => 'Status controleren';
	@override String get requestUncertainTitle => 'Niet zeker of de aanvraag is aangekomen';
	@override String get requestUncertainBody => 'De verbinding viel weg nadat de aanvraag was verstuurd. Controleer eerst de status. Je keuzes blijven staan.';
	@override String get requestStillAbsent => 'De server heeft deze aanvraag niet. Je kunt opnieuw indienen.';
	@override String get statusCheckFailed => 'De status kon niet worden gelezen. Probeer het opnieuw.';
	@override String get requestRefusedTitle => 'De server weigerde de aanvraag';
	@override String get requestRefusedForbidden => 'Je hebt hier geen rechten voor, of je limiet is bereikt. Er is niets aangevraagd.';
	@override String get requestRefusedDuplicate => 'Deze titel is al aangevraagd. Er is geen tweede aanvraag gemaakt.';
	@override String get requestDoneBody => 'De aanvraag staat bij je aanvragen en de status van de titel is opnieuw geladen.';
	@override String requestDoneSeasons({required Object seasons}) => 'Aangevraagd: ${seasons}.';
	@override String requestSeason({required Object number}) => 'Seizoen ${number} aanvragen';
	@override String requestSeasons({required Object count}) => '${count} seizoenen aanvragen';
	@override String seasonsChosen({required Object count, required Object total}) => '${count} van ${total} gekozen';
	@override String episodeCount({required Object count}) => '${count} afleveringen';
	@override String get targetUnavailableTitle => 'Serveropties niet geladen';
	@override String get targetUnavailableBody => 'Profiel en hoofdmap konden niet worden opgehaald. Indienen kan met de standaard van de aanvraagserver.';
	@override String get requestWithServerDefault => 'Aanvragen met serverstandaard';
	@override String get no4kServerTitle => 'Geen 4K-server ingesteld';
	@override String get no4kServerBody => 'Zet 4K uit om in HD aan te vragen.';
	@override String get noDefaultServerTitle => 'Geen standaardserver voor deze kwaliteit';
	@override String get noDefaultServerBody => 'De aanvraagserver heeft geen standaardinstantie waar deze aanvraag heen kan. Vraag de beheerder van de server om er een in te stellen.';
	@override String get serverDefault => 'Standaard van de server';
	@override String get adminOnly => 'alleen beheerder';
	@override String get editRequest => 'Aanvraag bewerken';
	@override String get saveChange => 'Wijziging opslaan';
	@override String get saving => 'Opslaan...';
	@override String get qualityFourK => 'Kwaliteit: 4K';
	@override String get qualityHd => 'Kwaliteit: standaard (HD)';
	@override String get editQualityFixed => 'De kwaliteit ligt vast na het aanvragen. Annuleer de aanvraag en vraag opnieuw aan om te wisselen.';
	@override String get editNotPendingTitle => 'Bewerken kan niet meer';
	@override String get editNotPendingBody => 'Alleen een aanvraag in afwachting is aan te passen. Daarna beslist de server.';
	@override String get editNothingToEdit => 'Aan deze aanvraag kun je hier niets wijzigen.';
	@override String get editForbiddenTitle => 'Je hebt hier geen rechten voor';
	@override String get editForbiddenBody => 'De server weigerde de wijziging. De aanvraag staat nog zoals hij stond.';
	@override String get editUncertainTitle => 'Niet zeker of de wijziging is opgeslagen';
	@override String get editUncertainBody => 'De verbinding viel weg nadat de wijziging was verstuurd. Controleer eerst de status. Je keuze blijft staan.';
	@override String get editStillOld => 'De server heeft nog de oude aanvraag. Je kunt opnieuw opslaan.';
	@override String get editNothingSaved => 'De server heeft niets gewijzigd: geen van de gekozen seizoenen is nog aan te vragen.';
	@override String get editKeepOneSeason => 'Kies minstens één seizoen. Annuleer de aanvraag om alles te laten vervallen.';
	@override String get editSaved => 'Wijziging opgeslagen';
	@override String get editLoadFailed => 'De aanvraag kon niet worden gelezen.';
	@override String get inThisRequest => 'In deze aanvraag';
	@override String get openTitle => 'Titel openen';
	@override String get moreActions => 'Meer acties';
	@override String get actionsNotPending => 'Deze aanvraag is niet meer in afwachting, dus er valt niets te beslissen.';
	@override String get actionsNoRight => 'Je hebt geen rechten om deze aanvraag te wijzigen.';
	@override String get ownRequest => 'jouw aanvraag';
	@override String get actionBusy => 'Bezig';
	@override String get actionFailed => 'De actie is mislukt. De lijst is opnieuw geladen.';
	@override String get actionUncertain => 'Niet zeker of de actie is uitgevoerd. De lijst is opnieuw geladen.';
	@override String get requestCancelled => 'Aanvraag geannuleerd';
	@override String get countsOwnScopeNote => 'Aantallen zijn alleen bekend voor alle aanvragen.';
	@override String get countsNotLoaded => 'Aantallen niet geladen.';
	@override String filterUnsupportedTitle({required Object status}) => 'Deze server kan niet filteren op ${status}';
	@override String get filterUnsupportedBody => 'Hij antwoordde met aanvragen in een andere status. Kies een ander filter.';
	@override String get ownScopeUnknown => 'Je aanvraagaccount is niet bekend. Verbind Aanvragen opnieuw in de instellingen.';
	@override String get noOwnRequestsYet => 'Je hebt nog niets aangevraagd.';
	@override String get discoverAction => 'Ontdekken';
	@override String get loadMoreFailed => 'Meer laden mislukt';
	@override String get myRequest => 'Mijn aanvraag';
	@override String get refreshStatus => 'Status verversen';
	@override String get requestMoreSeasons => 'Meer seizoenen aanvragen';
	@override String get openInLibrary => 'Openen in bibliotheek';
	@override String get searchInLibrary => 'Zoeken in bibliotheek';
	@override String get statusNotRefreshed => 'Status niet ververst. Wat je ziet kan verouderd zijn.';
	@override String get requestDeclinedNote => 'Je aanvraag is afgewezen.';
	@override String get notConfiguredBody => 'Koppel een Jellyseerr- of Overseerr-server om titels aan te vragen.';
	@override String get setUp => 'Instellen';
	@override String get searchIncomplete => 'Aanvragen antwoordde niet. Alleen je bibliotheek is doorzocht.';
	@override String get viaRequests => 'Via Aanvragen';
	@override String get searchIncompleteTitle => 'Aanvragen kon niet zoeken';
	@override String get editNotAllSaved => 'De server heeft de wijziging niet opgeslagen zoals gevraagd. Controleer je keuze en sla opnieuw op.';
	@override String get statusNotProven => 'Het antwoord van de server laat niet zien of het is aangekomen. Er wordt niets opnieuw verstuurd tot dat duidelijk is.';
	@override String get statusUnknownBadge => 'Status onbekend';
	@override String get storedTargetUnlisted => 'Het opgeslagen doel wordt niet meer door de server aangeboden. Het blijft zoals het is, tenzij je een ander kiest.';
	@override String get filterUnsupportedBySource => 'Aanvragen kan niet op deze status filteren. Daarom staat er geen lijst onder die naam.';
	@override String get railScope => 'Bereik';
	@override String get requestNotInOwnList => 'Die aanvraag staat niet meer in je eigen lijst. Hij is mogelijk afgehandeld of verwijderd.';
	@override late final _TranslationsSeerrCockpitNl cockpit = _TranslationsSeerrCockpitNl._(_root);
}

// Path: tautulli
class _TranslationsTautulliNl extends TranslationsTautulliEn {
	_TranslationsTautulliNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Tautulli';
	@override String get subtitle => 'Tautulli houdt bij wie wat kijkt op je Plex-server. Koppel hem om kijkers, statistieken en live activiteit in Pleya te zien.';
	@override String get adminOnlyNote => 'Tautulli heeft één sleutel die zijn hele beheer-API opent, dus die blijft op dit toestel en alleen jij ziet wat hij meldt. De mensen met wie je je server deelt merken er niets van en hoeven niets in te stellen.';
	@override String get useHistoryForRecommendations => 'Kijkgeschiedenis gebruiken voor aanbevelingen';
	@override String get useHistoryForRecommendationsDescription => 'Gebruikt kijkgeschiedenis van deze Tautulli-server om persoonlijke aanbevelingen te verbeteren voor elk profiel op dit apparaat. Elk profiel krijgt alleen zijn eigen geschiedenis en de verwerking blijft lokaal in Pleya.';
	@override String get integrationConflictNote => 'Er zijn twee verschillende Tautulli-koppelingen voor deze server gevonden, dus de kijkgeschiedenis wordt niet gebruikt tot je opnieuw koppelt met de koppeling die je wilt houden.';
	@override String get serverUrl => 'Tautulli-adres';
	@override String get serverUrlHint => 'http://192.168.1.10:8181 of https://tautulli.voorbeeld.nl';
	@override String get authMode => 'Hoe koppelen';
	@override String get modeDevice => 'Apparaat-token';
	@override String get modeDeviceHelp => 'Ga in Tautulli naar Settings, Tautulli Remote App, en registreer een apparaat. Plak het token hier binnen vijf minuten. Je vaste API-key blijft zo buiten de app, en je kunt dit ene apparaat later weer intrekken.';
	@override String get modeApiKey => 'API-key';
	@override String get modeApiKeyHelp => 'De vaste sleutel uit Settings, Web Interface. Die geeft volledige toegang tot Tautulli, dus gebruik hem alleen als het apparaat-token niet lukt.';
	@override String get deviceToken => 'Apparaat-token';
	@override String get apiKey => 'API-key';
	@override String get testConnection => 'Verbinding testen';
	@override String get save => 'Opslaan';
	@override String get connected => 'Verbonden';
	@override String get disconnect => 'Ontkoppelen';
	@override String get disconnectConfirm => 'Tautulli ontkoppelen?';
	@override String get disconnectConfirmBody => 'Pleya vergeet het adres en het token. Kijkers, statistieken en live activiteit verdwijnen tot je opnieuw koppelt.';
	@override String get setupOnDesktopNote => 'Makkelijker op je telefoon of computer: het adres en het token typen lastig met een afstandsbediening.';
	@override String get errorNetwork => 'Tautulli niet bereikbaar. Controleer het adres en of hij vanaf dit toestel te bereiken is.';
	@override String get errorAuth => 'Tautulli weigert deze sleutel.';
	@override String get errorTokenExpired => 'Tautulli weigert dit token. Een apparaat-token is maar vijf minuten geldig, dus maak een nieuwe aan en probeer opnieuw.';
	@override String get errorModeMismatch => 'Tautulli weigert dit token, en het lijkt op je permanente API-sleutel in plaats van op een apparaat-token. Zet hierboven om naar API-sleutel, of registreer een apparaat in Tautulli en plak dat token.';
	@override String get errorUrlRequired => 'Vul het adres van je Tautulli-server in.';
	@override String get errorTokenRequired => 'Vul een token in.';
	@override String get errorNotTautulli => 'Er antwoordt iets op dat adres, maar het is geen Tautulli. Controleer het adres en het basispad, en of er een loginpagina voor staat.';
	@override String errorServer({required Object code}) => 'Tautulli meldt een serverfout (HTTP ${code}).';
	@override String get errorGeneric => 'Koppelen is niet gelukt.';
}

// Path: nowWatching
class _TranslationsNowWatchingNl extends TranslationsNowWatchingEn {
	_TranslationsNowWatchingNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Nu aan het kijken';
	@override String get tooltip => 'Bekijk wie er nu kijkt';
	@override String streams({required Object count}) => '${count} streams';
	@override String get oneStream => '1 stream';
	@override String transcoding({required Object count}) => '${count} transcoderen';
	@override String get directPlay => 'Direct play';
	@override String get directStream => 'Direct stream';
	@override String get transcode => 'Transcoderen';
	@override String get paused => 'Gepauzeerd';
	@override String remaining({required Object time}) => '${time} over';
	@override String watchingNow({required Object name}) => '${name} kijkt dit nu';
	@override String get hardware => 'Hardware';
	@override String get onLan => 'Op je netwerk';
	@override String get onWan => 'Van buiten';
	@override String get unavailable => 'Tautulli gaf geen antwoord';
	@override String get sidebarLabel => 'Nu aan het kijken';
}

// Path: sourcePicker
class _TranslationsSourcePickerNl extends TranslationsSourcePickerEn {
	_TranslationsSourcePickerNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get playTitle => 'Kies waar je wilt afspelen';
	@override String get detailsTitle => 'Kies een bron voor de details';
	@override String get availableOnOneServer => 'Beschikbaar op 1 server';
	@override String availableOnManyServers({required Object count}) => 'Beschikbaar op ${count} servers';
	@override String get oneServerUnchecked => '1 server kon niet worden gecontroleerd';
	@override String manyServersUnchecked({required Object count}) => '${count} servers konden niet worden gecontroleerd';
	@override String get checkingMoreSources => 'Meer bronnen controleren…';
	@override String get lastUsed => 'Laatst gebruikt';
	@override String get currentSource => 'Huidige bron';
	@override String get unavailable => 'Niet beschikbaar';
	@override String get signInRequired => 'Opnieuw aanmelden vereist';
	@override String resumeAt({required Object position}) => 'Hervatten op ${position}';
	@override String get watched => 'Bekeken';
	@override String get noneReachableTitle => 'Geen bron is momenteel bereikbaar.';
	@override String get reauthRequiredTitle => 'Meld je opnieuw aan om deze titel te bereiken.';
	@override String get manageServers => 'Servers beheren';
	@override String get source => 'Bron';
	@override String sourceLabel({required Object source}) => 'Bron: ${source}';
	@override String get change => 'Wijzigen';
	@override String get playbackFailedTitle => 'Deze bron kon niet worden afgespeeld.';
	@override String get detailLoadFailedTitle => 'Deze titel kon niet worden geladen.';
	@override String get chooseAnotherSource => 'Andere bron kiezen';
	@override String rowSemantics({required Object index, required Object count, required Object description}) => 'Bron ${index} van ${count}: ${description}';
	@override String get preferredServer => 'Voorkeursserver';
	@override String setPreferredServer({required Object server}) => 'Altijd ${server} gebruiken';
	@override String playOnServer({required Object server}) => 'Afspelen op ${server}';
}

// Path: unifiedCatalog
class _TranslationsUnifiedCatalogNl extends TranslationsUnifiedCatalogEn {
	_TranslationsUnifiedCatalogNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get moviesTitle => 'Films';
	@override String get seriesTitle => 'Series';
	@override String sources({required Object count}) => '${count} bronnen';
	@override String get allSources => 'Alle bronnen';
	@override String get oneSource => '1 bron';
	@override String seasons({required Object count}) => '${count} seizoenen';
	@override String get oneSeason => '1 seizoen';
	@override String titleCount({required Object count}) => '${count} titels';
	@override String get oneTitle => '1 titel';
	@override String titlesLoaded({required Object count}) => '${count} titels geladen';
	@override String get jumpTo => 'Spring naar';
	@override String get loadMore => 'Meer laden';
	@override String get loadingMore => 'Meer laden…';
	@override late final _TranslationsUnifiedCatalogSortNl sort = _TranslationsUnifiedCatalogSortNl._(_root);
	@override late final _TranslationsUnifiedCatalogRailNl rail = _TranslationsUnifiedCatalogRailNl._(_root);
	@override late final _TranslationsUnifiedCatalogFiltersNl filters = _TranslationsUnifiedCatalogFiltersNl._(_root);
	@override late final _TranslationsUnifiedCatalogStatesNl states = _TranslationsUnifiedCatalogStatesNl._(_root);
	@override late final _TranslationsUnifiedCatalogSemanticsNl semantics = _TranslationsUnifiedCatalogSemanticsNl._(_root);
	@override late final _TranslationsUnifiedCatalogDiscoveryNl discovery = _TranslationsUnifiedCatalogDiscoveryNl._(_root);
	@override late final _TranslationsUnifiedCatalogHomeNl home = _TranslationsUnifiedCatalogHomeNl._(_root);
	@override late final _TranslationsUnifiedCatalogHomeRowsNl homeRows = _TranslationsUnifiedCatalogHomeRowsNl._(_root);
	@override String get onePlay => '1 keer';
	@override String plays({required Object count}) => '${count} keer';
}

// Path: tvNavigation
class _TranslationsTvNavigationNl extends TranslationsTvNavigationEn {
	_TranslationsTvNavigationNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get activeDestination => 'huidige sectie';
	@override String get attentionRequired => 'vereist aandacht';
}

// Path: tvMyPleya
class _TranslationsTvMyPleyaNl extends TranslationsTvMyPleyaEn {
	_TranslationsTvMyPleyaNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get groupContent => 'Mijn content';
	@override String get groupSources => 'Bibliotheken en bronnen';
	@override String get groupPleya => 'Pleya';
	@override String serversOnline({required Object online, required Object total}) => '${online} van ${total} servers online';
	@override String get noServers => 'Geen servers verbonden';
	@override String get statusOnline => 'Online';
	@override String get servers => 'Servers';
	@override String get activity => 'Activiteit';
	@override String get logs => 'Logboeken';
	@override String get watchlistSubtitle => 'Bewaarde films en series';
	@override String get requestsSubtitle => 'Verzoeken en ontdekken';
	@override String get downloadsSubtitle => 'Offline en synchronisatieregels';
	@override String get librariesSubtitle => 'Media, collecties, afspeellijsten';
	@override String get libraryManagementSubtitle => 'Mediabibliotheken beheren';
	@override String get collectionsSubtitle => 'Collecties uit je bibliotheken';
	@override String get playlistsSubtitle => 'Afspeellijsten van verbonden servers';
	@override String get serversSubtitle => 'Verbindingen en lokale bronnen';
	@override String get activitySubtitle => 'Nu aan het kijken';
	@override String get watchTogetherSubtitle => 'Kijk gelijk met vrienden';
	@override String get settingsSubtitle => 'Weergave, speler, trackers';
	@override String get logsSubtitle => 'Logbestanden en crashrapportage';
	@override String get aboutSubtitle => 'Versie en licenties';
	@override String get logoutSubtitle => 'Afmelden op dit apparaat';
	@override late final _TranslationsTvMyPleyaSemanticsNl semantics = _TranslationsTvMyPleyaSemanticsNl._(_root);
	@override String libraryCount({required Object count}) => '${count} bibliotheken';
	@override String get eyebrow => 'Jouw persoonlijke ruimte';
	@override String heading({required Object name}) => 'Jouw wereld, ${name}.';
	@override String get headingNoName => 'Jouw wereld.';
	@override String get subline => 'Bewaar wat je mooi vindt. Vind het moeiteloos terug.';
	@override String get bigPEyebrow => 'Big P · jouw assistent';
	@override String get bigPTitle => 'Wat wil je kijken?';
	@override String get bigPSubtitle => 'Vraag, ontdek en vind sneller iets goeds.';
	@override String get bigPAction => 'Vraag Big P';
	@override String get quickLinks => 'Snel naar';
}

// Path: tvAccountMenu
class _TranslationsTvAccountMenuNl extends TranslationsTvAccountMenuEn {
	_TranslationsTvAccountMenuNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Profiel';
	@override String signedInAs({required Object name}) => 'Je bent ingelogd als ${name}';
	@override String get switchProfile => 'Wissel profiel';
	@override String get switchProfileSubtitle => 'Kies een ander profiel';
	@override String get logout => 'Uitloggen';
	@override String get logoutSubtitle => 'Bevestig voordat je uitlogt';
}

// Path: tvOfflineHome
class _TranslationsTvOfflineHomeNl extends TranslationsTvOfflineHomeEn {
	_TranslationsTvOfflineHomeNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Geen server bereikbaar';
	@override String get body => 'Geen van je servers reageert nu. Verbind opnieuw zodra een van hen weer online is. Mijn Pleya en Instellingen blijven ondertussen bereikbaar.';
	@override String get manageServers => 'Servers beheren';
}

// Path: tvContextMenu
class _TranslationsTvContextMenuNl extends TranslationsTvContextMenuEn {
	_TranslationsTvContextMenuNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Acties';
	@override String menuSemantics({required Object index, required Object count, required Object label}) => 'Actie ${index} van ${count}: ${label}';
	@override String get noUsableSource => 'Er is momenteel geen bron bereikbaar, dus dit kan nu niet worden gewijzigd.';
	@override String doneOnAll({required Object count}) => 'Gereed op alle ${count} bronnen';
	@override String doneOnSome({required Object done, required Object total}) => 'Gereed op ${done} van ${total} bronnen. De rest wordt opnieuw geprobeerd zodra ze weer online zijn.';
	@override String doneOnSomeNoRetry({required Object done, required Object total}) => 'Gereed op ${done} van ${total} bronnen.';
	@override String get failed => 'Dat is niet gelukt';
	@override String get moreInfo => 'Meer info';
	@override String get changeSource => 'Bron wijzigen';
}

// Path: languageSettings
class _TranslationsLanguageSettingsNl extends TranslationsLanguageSettingsEn {
	_TranslationsLanguageSettingsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Taal en ondertitels';
	@override String get description => 'Audio- en ondertiteltalen, en de series die hun eigen keuze houden';
	@override String get globalHeader => 'Algemeen';
	@override String globalOwner({required Object name}) => 'Pleya-profiel ${name} · geldt voor alle content zonder eigen serievoorkeur';
	@override String get globalOwnerNoProfile => 'Pleya-profiel · geldt voor alle content zonder eigen serievoorkeur';
	@override String get audio => 'Audio';
	@override String get audioFallbackNote => 'Ontbreekt de taal, dan de standaardtrack van het bestand';
	@override String get subtitles => 'Ondertitels';
	@override String get subtitlesNote => 'Voorkeurstaal voor alle content';
	@override String get subtitleFallback => 'Fallback ondertitels';
	@override String get subtitleFallbackNote => 'Ontbreekt je voorkeurstaal, dan deze. Ontbreekt die ook, dan gaan ondertitels uit';
	@override String get subtitleDisplay => 'Ondertitels tonen';
	@override String get subtitleDisplayNote => 'Wanneer ondertitels vanzelf aangaan';
	@override String get subtitleDisplayForeign => 'Bij vreemde taal';
	@override String get subtitleDisplayAlways => 'Altijd';
	@override String get subtitleDisplayNever => 'Nooit automatisch';
	@override String get originalLanguage => 'Originele taal';
	@override String get noPreference => 'Geen voorkeur';
	@override String get off => 'uit';
	@override String get global => 'globaal';
	@override String get forced => 'geforceerd';
	@override String get rememberHeader => 'Onthouden';
	@override String get seriesHeader => 'Per serie';
	@override String seriesCount({required Object count}) => '${count} series · ontstaan vanzelf als je tijdens een serie een andere taal kiest';
	@override String get seriesEmpty => 'Serievoorkeuren ontstaan vanzelf als je tijdens een serie een andere taal kiest.';
	@override String get seriesFootnote => 'Selecteer een serie om de voorkeur te bekijken of terug te zetten naar de globale voorkeur. Een aflevering die de taal mist, verandert hier niets aan.';
	@override String get seriesFull => 'De lijst is vol, voor alle profielen samen. Bij een nieuwe keuze valt de oudste weg.';
	@override String rowLanguages({required Object audio, required Object subtitles}) => 'Audio: ${audio} · Ondertitels: ${subtitles}';
	@override String rowOrigin({required Object date, required Object episode, required Object device}) => 'Gekozen op ${date} bij ${episode} · ${device}';
	@override String rowOriginNoEpisode({required Object date, required Object device}) => 'Gekozen op ${date} · ${device}';
	@override String rowOriginNoDevice({required Object date}) => 'Gekozen op ${date}';
	@override String sheetOriginEpisode({required Object date, required Object episode, required Object device}) => 'Serievoorkeur, gekozen op ${date} bij ${episode} op ${device}.';
	@override String sheetOrigin({required Object date}) => 'Serievoorkeur, gekozen op ${date}.';
	@override String get sheetScopeLogical => 'Geldt overal waar Pleya deze serie als dezelfde herkent.';
	@override String get sheetScopeServer => 'Geldt op de bron waar je hem koos.';
	@override String sheetProfileValue({required Object value}) => 'Pleya-profiel: ${value}';
	@override String get useGlobal => 'Gebruik globale voorkeur';
	@override String get useGlobalNote => 'wist deze serievoorkeur';
	@override String get sheetFooter => 'Een andere taal kies je tijdens het kijken, in het infopaneel.';
	@override String toastRemembered({required Object kind, required Object language, required Object title}) => '${kind}: ${language} · onthouden voor ${title}';
	@override String toastRememberedDetail({required Object global}) => 'Volgende afleveringen starten zo. Je globale voorkeur blijft ${global}.';
	@override String get toastRememberedDetailNoGlobal => 'Volgende afleveringen starten zo.';
	@override String toastSessionOnly({required Object kind, required Object language}) => '${kind}: ${language} · alleen deze keer';
	@override String toastSessionOnlyDetail({required Object title}) => 'Onthouden per serie staat uit, dus er is niets bewaard voor ${title}.';
	@override String toastFallback({required Object wanted, required Object kind, required Object actual}) => 'Geen ${wanted} ${kind} in deze aflevering · nu ${actual}';
	@override String toastFallbackOff({required Object wanted}) => 'Geen ${wanted} ondertitels in deze aflevering · ondertitels uit';
	@override String toastFallbackDetailSeries({required Object title, required Object wanted}) => 'Je voorkeur voor ${title} blijft ${wanted} en geldt weer zodra een aflevering hem heeft.';
	@override String toastFallbackDetailGlobal({required Object wanted}) => 'Je globale voorkeur blijft ${wanted} en geldt weer zodra een aflevering hem heeft.';
	@override String get kindAudio => 'Audio';
	@override String get kindSubtitles => 'Ondertitels';
}

// Path: assistant
class _TranslationsAssistantNl extends TranslationsAssistantEn {
	_TranslationsAssistantNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override late final _TranslationsAssistantHouseholdNl household = _TranslationsAssistantHouseholdNl._(_root);
	@override late final _TranslationsAssistantKidsNl kids = _TranslationsAssistantKidsNl._(_root);
	@override late final _TranslationsAssistantMemoryNl memory = _TranslationsAssistantMemoryNl._(_root);
	@override String get tileTitle => 'Big P';
	@override String get tileSubtitle => 'Pleya Assistant';
	@override String get providerLabel => 'AI-provider';
	@override late final _TranslationsAssistantMobileNl mobile = _TranslationsAssistantMobileNl._(_root);
	@override late final _TranslationsAssistantLockedNl locked = _TranslationsAssistantLockedNl._(_root);
	@override late final _TranslationsAssistantSetupNl setup = _TranslationsAssistantSetupNl._(_root);
	@override late final _TranslationsAssistantIdleNl idle = _TranslationsAssistantIdleNl._(_root);
	@override late final _TranslationsAssistantExamplesNl examples = _TranslationsAssistantExamplesNl._(_root);
	@override late final _TranslationsAssistantListeningNl listening = _TranslationsAssistantListeningNl._(_root);
	@override late final _TranslationsAssistantWorkingNl working = _TranslationsAssistantWorkingNl._(_root);
	@override late final _TranslationsAssistantStepsNl steps = _TranslationsAssistantStepsNl._(_root);
	@override late final _TranslationsAssistantJobsNl jobs = _TranslationsAssistantJobsNl._(_root);
	@override late final _TranslationsAssistantResultNl result = _TranslationsAssistantResultNl._(_root);
	@override late final _TranslationsAssistantActionsNl actions = _TranslationsAssistantActionsNl._(_root);
	@override late final _TranslationsAssistantConfirmNl confirm = _TranslationsAssistantConfirmNl._(_root);
	@override late final _TranslationsAssistantNotesNl notes = _TranslationsAssistantNotesNl._(_root);
	@override late final _TranslationsAssistantEndsNl ends = _TranslationsAssistantEndsNl._(_root);
	@override String get summonHint => 'Houd Play/Pauze ingedrukt om Big P op te roepen';
	@override String get contextAction => 'Vraag Big P';
	@override late final _TranslationsAssistantSettingsNl settings = _TranslationsAssistantSettingsNl._(_root);
	@override late final _TranslationsAssistantTasksNl tasks = _TranslationsAssistantTasksNl._(_root);
	@override String get youAsked => 'Je vroeg:';
	@override late final _TranslationsAssistantOptionNl option = _TranslationsAssistantOptionNl._(_root);
	@override late final _TranslationsAssistantDisplaysNl displays = _TranslationsAssistantDisplaysNl._(_root);
	@override late final _TranslationsAssistantClarifyNl clarify = _TranslationsAssistantClarifyNl._(_root);
	@override late final _TranslationsAssistantFollowUpNl followUp = _TranslationsAssistantFollowUpNl._(_root);
	@override late final _TranslationsAssistantMatchNl match = _TranslationsAssistantMatchNl._(_root);
}

// Path: playbackHandoff
class _TranslationsPlaybackHandoffNl extends TranslationsPlaybackHandoffEn {
	_TranslationsPlaybackHandoffNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get button => 'Pleya Fly';
	@override String get description => 'Verder kijken op een ander apparaat';
	@override String get title => 'Pleya Fly';
	@override String resumeFrom({required Object title, required Object time}) => '${title} · verder vanaf ${time}';
	@override String get thisIphone => 'Deze iPhone';
	@override String get thisIpad => 'Deze iPad';
	@override String get playingHere => 'Speelt nu';
	@override String get playingUntil => 'Speelt hier tot de Apple TV begint';
	@override String get tvReady => 'Apple TV · Pleya open';
	@override String get starting => 'Starten op de Apple TV…';
	@override String switching({required Object profile}) => 'De Apple TV wisselt naar profiel ${profile}…';
	@override String switchingPin({required Object profile}) => 'Voer op de Apple TV de pincode van ${profile} in';
	@override String get pinNotEntered => 'Pincode niet ingevoerd op de Apple TV. Het blijft hier spelen.';
	@override String get wrongProfile => 'Gebruikt een ander profiel. Kies op de Apple TV jouw profiel en probeer het opnieuw.';
	@override String get footer => 'Geen AirPlay: Pleya op de Apple TV speelt zelf verder. Staat hij er niet bij? Open Pleya op de Apple TV.';
	@override String get noneFoundTitle => 'Geen Apple TV gevonden';
	@override String get noneFound => 'Een Apple TV kan Pleya niet zelf openen. Open Pleya op je Apple TV en zorg dat beide op hetzelfde wifi-netwerk zitten.';
	@override String get searchAgain => 'Opnieuw zoeken';
	@override String failedTitle({required Object name}) => '${name} startte niet';
	@override String get failedBody => 'Je kijkt hier verder';
	@override String playingOn({required Object name}) => 'Speelt nu op ${name}';
	@override String get playingOnBody => 'Verder met de afstandsbediening van je Apple TV';
	@override String received({required Object from}) => 'Overgedragen vanaf ${from}';
	@override String receivedBody({required Object title, required Object time}) => '${title} · verder vanaf ${time}';
	@override String get continueOn => 'Verder kijken op';
	@override String get phoneReady => 'Pleya open';
	@override String get searchingPhones => 'Zoeken naar iPhone en iPad…';
	@override String startingOn({required Object name}) => 'Starten op ${name}…';
	@override String switchingOn({required Object name, required Object profile}) => '${name} wisselt naar profiel ${profile}…';
	@override String switchingPinOn({required Object name}) => 'Voer op ${name} de pincode in';
	@override String wrongProfileOn({required Object name}) => 'Gebruikt een ander profiel. Kies op ${name} jouw profiel en probeer het opnieuw.';
	@override String pinNotEnteredOn({required Object name}) => 'Pincode niet ingevoerd op ${name}. Het blijft hier spelen.';
	@override String get noPhoneTitle => 'Geen iPhone of iPad gevonden';
	@override String get noPhone => 'Een Apple TV kan Pleya op je iPhone niet zelf openen. Open Pleya op je iPhone of iPad op hetzelfde wifi-netwerk.';
	@override String get noPhoneHostDown => 'Deze Apple TV is nu niet vindbaar in je netwerk. Controleer of Companion-afstandsbediening aan staat in Instellingen en of je server verbonden is, en zoek over een minuut opnieuw.';
	@override String resumeAt({required Object time}) => 'Verder vanaf ${time}';
	@override String get playingOnPhoneBody => 'Kijk verder op je iPhone of iPad';
}

// Path: flyFollow
class _TranslationsFlyFollowNl extends TranslationsFlyFollowEn {
	_TranslationsFlyFollowNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String playingOn({required Object name}) => 'Speelt op ${name}';
	@override String at({required Object time}) => 'bij ${time}';
	@override String get take => 'Meenemen';
	@override String get unsupported => 'Meenemen kan niet: een lokale map, Pleya Share of live tv';
	@override String busy({required Object name}) => 'Samen kijken loopt al op ${name}';
	@override String get busyHere => 'Samen kijken loopt al';
	@override String get unreachable => 'Dit profiel kan de server van deze titel niet bereiken';
	@override String get failedTitle => 'Meenemen lukte niet';
	@override String failedBody({required Object name}) => '${name} speelt gewoon door';
	@override String syncedWith({required Object name}) => 'Synchroon met ${name}';
	@override String get soundOn => 'Geluid aan';
	@override String tvStopped({required Object name}) => '${name} is gestopt';
	@override String get tvStoppedBody => 'Meekijken is gestopt';
	@override String watchingAlong({required Object name}) => '${name} kijkt mee';
	@override String get watchingAlongBody => 'Synchroon · pauzeren en spoelen gelden voor beide';
	@override String received({required Object from}) => 'Meekijken met ${from}';
	@override String deviceReady({required Object name}) => '${name} · Pleya open';
	@override String get move => 'Verplaatsen';
	@override String moveSubtitle({required Object device}) => 'Verder op de ${device}, de Apple TV stopt';
	@override String followSubtitle({required Object device}) => 'De Apple TV speelt door, de ${device} kijkt synchroon mee';
	@override String followingOn({required Object name}) => 'Meenemen naar ${name}…';
	@override String side({required Object device}) => 'Meenemen start op de ${device} zonder geluid. Pauzeren en spoelen werkt op beide schermen. Gaat de ${device} op slot of sluit je hem, dan speelt de Apple TV door.';
	@override String get busyPhone => 'Samen kijken loopt al op deze telefoon';
}

// Path: localLibrary
class _TranslationsLocalLibraryNl extends TranslationsLocalLibraryEn {
	_TranslationsLocalLibraryNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get playbackUnavailable => 'Maak verbinding met de server of download deze video om af te spelen.';
	@override String get title => 'Lokale bibliotheek';
	@override String get enable => 'Offline index inschakelen';
	@override String get description => 'Bewaar metadata en posters van al je bibliotheken op dit apparaat. De eerste download kan lang duren en veel opslag gebruiken. Video’s worden niet gedownload.';
	@override String get wifiOnly => 'Alleen via wifi synchroniseren';
	@override String get wifiDescription => 'Pauzeer vooraf ophalen via mobiele data. Zet uit om ook mobiele data toe te staan.';
	@override String get status => 'Status';
	@override String get disabled => 'Vooraf ophalen staat uit. Eerder opgeslagen inhoud blijft beschikbaar.';
	@override String get syncing => 'Metadata en posters ophalen…';
	@override String get ready => 'Lokale bibliotheek is bijgewerkt';
	@override String get wifi => 'Wachten op wifi';
	@override String get offline => 'Offline · opgeslagen inhoud wordt getoond';
	@override String get storage => 'Gepauzeerd · onvoldoende vrije opslag. Er is niets gewist.';
	@override String get storageUnavailable => 'Gepauzeerd · vrije opslag kon niet worden gecontroleerd';
	@override String get paused => 'Gepauzeerd · hervat zodra Pleya actief is';
	@override String get error => 'Bijwerken onvolledig · eerder opgeslagen inhoud is behouden';
	@override String progress({required Object count}) => '${count} items verwerkt';
	@override String get usage => 'Gebruik van opslagruimte';
	@override String get lastSync => 'Laatste synchronisatie';
	@override String get never => 'Nog niet voltooid';
	@override String get syncNow => 'Nu synchroniseren';
	@override String get clear => 'Lokale gegevens wissen';
	@override String get clearMessage => 'De lokaal opgeslagen bibliotheekmetadata en posters van dit profiel wissen? Inhoud op de server en gedownloade video’s blijven behouden.';
	@override String get afterClear => 'Lokale bibliotheek gewist';
	@override String get chooseAfterClear => 'Vooraf ophalen uitzetten of je bibliotheek opnieuw ophalen? Je netwerkvoorkeur blijft gelden.';
	@override String get keepOff => 'Vooraf ophalen uitzetten';
	@override String get refill => 'Bibliotheek opnieuw ophalen';
}

// Path: settingsStudio
class _TranslationsSettingsStudioNl extends TranslationsSettingsStudioEn {
	_TranslationsSettingsStudioNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get forYou => 'Voor jou';
	@override String get connectionsAndProfiles => 'Verbindingen en profielen';
	@override String get system => 'Systeem';
	@override String get integrations => 'Koppelingen';
	@override String get libraryAndHome => 'Bibliotheek & Home';
	@override String get personal => 'Persoonlijk';
	@override String get mainTagline => 'Maak Pleya helemaal van jou.';
	@override String get tvTagline => 'Jouw kijkervaring, tot in detail.';
	@override String get appearanceHeadline => 'Zo ziet jouw Pleya eruit';
	@override String get livePreview => 'Live voorbeeld';
	@override String get yourLibrary => 'Jouw bibliotheek';
	@override String get viewPreview => 'Bekijk voorbeeld';
	@override String get playbackExperience => 'Afspeelervaring';
	@override String get yourWatchlist => 'Je kijklijst';
	@override String get yourContent => 'Jouw content';
	@override String get lightMode => 'Lichte modus';
	@override String get darkMode => 'Donkere modus';
	@override String get oledMode => 'OLED-modus';
	@override String get systemMode => 'Systeemmodus';
	@override String get posterView => 'Posterweergave';
	@override String get listView => 'Lijstweergave';
	@override String get libraries => 'Bibliotheken';
	@override String get serversAndSources => 'Servers en bronnen';
	@override String get contentAndWindow => 'Inhoud en venster';
	@override String get quality => 'Kwaliteit';
	@override String get maintenance => 'Onderhoud';
	@override String densityValue({required Object value}) => '${value} van 5';
	@override String get existingSources => 'Bestaande bronnen';
	@override String get preferredAudio => 'Voorkeurstaal audio';
	@override String get preferredSubtitles => 'Voorkeurstaal ondertitels';
	@override String get subtitleWhen => 'Ondertitels altijd / vreemde taal / nooit';
	@override String get reorderRows => 'Rijen in volgorde slepen';
	@override String get rowVisibility => 'Rij zichtbaar of verborgen';
	@override String get addOwnRow => 'Eigen rij toevoegen';
	@override String get removeOwnRow => 'Eigen rij verwijderen';
	@override String get chooseRowToRemove => 'Welke rij?';
	@override String get hiddenContinueWatching => 'Verborgen Verder kijken beheren';
	@override String get storage => 'Opslag';
	@override String get managePlex => 'Plex-servers beheren';
	@override String get manageJellyfin => 'Jellyfin-bronnen beheren';
	@override String get manageEmby => 'Emby-bronnen beheren';
	@override String get managePleyaServer => 'Pleya Server-bronnen beheren';
	@override String get removeSource => 'Bron ontkoppelen / verwijderen';
	@override String get linkPlex => 'Plex-account koppelen';
	@override String get addJellyfin => 'Jellyfin toevoegen';
	@override String get addEmby => 'Emby toevoegen';
	@override String get addPleyaServer => 'Pleya Server toevoegen';
	@override String get tvFooterHint => 'Menu: terug · Selecteer: openen of schakelen';
	@override String get video => 'Video';
	@override String get controls => 'Besturing';
	@override String get diagnostics => 'Diagnose';
	@override String get activeProfile => 'Actief profiel';
}

// Path: seerrIssues
class _TranslationsSeerrIssuesNl extends TranslationsSeerrIssuesEn {
	_TranslationsSeerrIssuesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Meldingen';
	@override String get subtitle => 'Gemelde problemen met films en series';
	@override String get open => 'Open';
	@override String get resolved => 'Opgelost';
	@override String get mine => 'Mijn meldingen';
	@override String get empty => 'Geen meldingen in dit overzicht.';
	@override String get loadMore => 'Meer laden';
	@override String get video => 'Beeld';
	@override String get audio => 'Geluid';
	@override String get subtitles => 'Ondertiteling';
	@override String get other => 'Overig';
	@override String seasonNumber({required Object number}) => 'Seizoen ${number}';
	@override String episodeNumber({required Object number}) => 'Aflevering ${number}';
	@override String number({required Object number}) => 'Melding #${number}';
	@override String get unknownAuthor => 'Onbekende gebruiker';
	@override String get reply => 'Schrijf een reactie';
	@override String get sendReply => 'Reactie plaatsen';
	@override String get resolve => 'Markeren als opgelost';
	@override String get reopen => 'Melding heropenen';
	@override String get unavailable => 'Meldingen zijn niet beschikbaar voor dit account.';
	@override String get serverUnsupported => 'Deze server ondersteunt geen meldingen.';
	@override String get loadFailed => 'Meldingen ophalen uit Seerr is mislukt.';
	@override String get changeUnconfirmed => 'Seerr heeft je wijziging niet bevestigd. Controleer het gesprek voordat je het opnieuw probeert.';
	@override String get quickReplies => 'Snel antwoorden';
	@override String get quickLooking => 'Ik kijk ernaar';
	@override String get quickNewVersion => 'Ik heb een nieuwe versie gevraagd';
	@override String get quickFixed => 'Opgelost, probeer het opnieuw';
	@override String get tileOpen => 'open';
	@override String get tileResolved => 'opgelost';
}

// Path: pleyaNotifications
class _TranslationsPleyaNotificationsNl extends TranslationsPleyaNotificationsEn {
	_TranslationsPleyaNotificationsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get pushTitle => 'Push op dit toestel';
	@override String get pushExplanation => 'Ontvang nieuwe aanwinsten van je eigen Pleya Server, ook als Pleya gesloten is. iOS vraagt toestemming zodra je een categorie aanzet.';
	@override String pushOneAccount({required Object name}) => 'Op dit toestel gaat push van deze server naar één account. Nu is dat ${name}; aanzetten hier zet het daar uit.';
	@override String get pushOffline => 'Wijzigingen gaan in zodra dit toestel de server weer kan bereiken.';
	@override String get pushPending => 'De pushvoorkeuren konden niet worden bevestigd. Controleer de toestemming in iOS en probeer opnieuw.';
	@override String get title => 'Notificaties';
	@override String get subtitle => 'Kies welke updates je ontvangt';
	@override String get settings => 'Notificatievoorkeuren';
	@override String get enable => 'Notificaties in Pleya inschakelen';
	@override String get explanation => 'Kies welke updates je in Pleya wilt zien. Alle categorieën staan standaard uit.';
	@override String get disabled => 'Notificaties staan uit. Kies in de voorkeuren welke updates je wilt ontvangen.';
	@override String get empty => 'Geen nieuwe updates.';
	@override String get requests => 'Updates over mijn aanvragen';
	@override String get reports => 'Updates over mijn meldingen';
	@override String get movies => 'Nieuwe films in mijn bibliotheken';
	@override String get episodes => 'Nieuwe afleveringen in mijn bibliotheken';
	@override String get releases => 'Releasedatums van gevolgde films en series';
	@override String get app => 'Nieuwe Pleya-versies';
	@override String get manageRequests => 'Nieuwe aanvragen om te beoordelen';
	@override String get manageRequestsTitle => 'Aanvragen beheren';
	@override String get manageReports => 'Nieuwe gebruikersmeldingen';
	@override String version({required Object version}) => 'Pleya ${version} is beschikbaar';
	@override String get loadPartial => 'Sommige updates konden niet worden geladen.';
	@override String get saveFailed => 'Je voorkeuren konden niet worden opgeslagen.';
}

// Path: settings.displayMaxResolutionOptions
class _TranslationsSettingsDisplayMaxResolutionOptionsNl extends TranslationsSettingsDisplayMaxResolutionOptionsEn {
	_TranslationsSettingsDisplayMaxResolutionOptionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get auto => 'Automatisch';
	@override String get hd1080 => '1080p';
	@override String get uhd2160 => '4K';
}

// Path: settings.displayMaxResolutionOptionDescriptions
class _TranslationsSettingsDisplayMaxResolutionOptionDescriptionsNl extends TranslationsSettingsDisplayMaxResolutionOptionDescriptionsEn {
	_TranslationsSettingsDisplayMaxResolutionOptionDescriptionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get auto => 'Volg het scherm waar de app het kan uitlezen';
	@override String get hd1080 => 'Vraag nooit meer dan 1920x1080';
	@override String get uhd2160 => 'Vraag nooit meer dan 3840x2160';
}

// Path: search.filters
class _TranslationsSearchFiltersNl extends TranslationsSearchFiltersEn {
	_TranslationsSearchFiltersNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get all => 'Alles';
	@override String get movies => 'Films';
	@override String get shows => 'Series';
	@override String get episodes => 'Afleveringen';
	@override String get people => 'Personen';
	@override String get other => 'Overig';
}

// Path: hotkeys.actions
class _TranslationsHotkeysActionsNl extends TranslationsHotkeysActionsEn {
	_TranslationsHotkeysActionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get playPause => 'Afspelen/Pauzeren';
	@override String get volumeUp => 'Volume omhoog';
	@override String get volumeDown => 'Volume omlaag';
	@override String seekForward({required Object seconds}) => 'Vooruitspoelen (${seconds}s)';
	@override String seekBackward({required Object seconds}) => 'Terugspoelen (${seconds}s)';
	@override String get fullscreenToggle => 'Volledig scherm';
	@override String get muteToggle => 'Dempen';
	@override String get subtitleToggle => 'Ondertiteling';
	@override String get audioTrackNext => 'Volgende audiotrack';
	@override String get subtitleTrackNext => 'Volgende ondertiteltrack';
	@override String get chapterNext => 'Volgend hoofdstuk';
	@override String get chapterPrevious => 'Vorig hoofdstuk';
	@override String get episodeNext => 'Volgende aflevering';
	@override String get episodePrevious => 'Vorige aflevering';
	@override String get speedIncrease => 'Snelheid verhogen';
	@override String get speedDecrease => 'Snelheid verlagen';
	@override String get speedReset => 'Snelheid resetten';
	@override String get zoomIn => 'Inzoomen';
	@override String get zoomOut => 'Uitzoomen';
	@override String get zoomReset => 'Zoom resetten';
	@override String get subSeekNext => 'Naar volgende ondertitel';
	@override String get subSeekPrev => 'Naar vorige ondertitel';
	@override String get shaderToggle => 'Shaders aan/uit';
	@override String get skipMarker => 'Intro/aftiteling overslaan';
	@override String get screenshot => 'Schermafbeelding maken';
}

// Path: videoControls.tracksPanel
class _TranslationsVideoControlsTracksPanelNl extends TranslationsVideoControlsTracksPanelEn {
	_TranslationsVideoControlsTracksPanelNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get button => 'Audio, ondertitels en kwaliteit';
	@override String get size => 'Grootte';
	@override String get sizeExtraSmall => 'Extra klein';
	@override String get sizeSmall => 'Klein';
	@override String get sizeMedium => 'Middel';
	@override String get sizeLarge => 'Groot';
	@override String get sizeExtraLarge => 'Extra groot';
	@override String get delay => 'Vertraging';
	@override String get originalOnly => 'Deze bron speelt alleen in originele kwaliteit';
	@override String get loading => 'Sporen laden';
}

// Path: videoControls.tvPanel
class _TranslationsVideoControlsTvPanelNl extends TranslationsVideoControlsTvPanelEn {
	_TranslationsVideoControlsTvPanelNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get information => 'Informatie';
	@override String get audio => 'Geluid';
	@override String get tracks => 'Sporen';
	@override String get options => 'Opties';
	@override String get more => 'Meer…';
	@override String get video => 'Video';
	@override String get display => 'Weergave';
	@override String get playback => 'Afspelen';
	@override String get output => 'Uitvoer';
	@override String get styleAndTiming => 'Stijl en timing';
	@override String get volumeBoost => 'Volumeversterking';
	@override String get volumeBoostHint => 'Voor stille titels; werkt op het geluid van Pleya zelf';
	@override String volumeBoostStep({required Object percent}) => '+${percent}%';
	@override String get paused => 'Gepauzeerd';
	@override String get passthroughSetsLevel => 'Dolby-passthrough loopt; je receiver bepaalt het niveau';
	@override String chaptersOf({required Object current, required Object total}) => '${current} van ${total}';
	@override String get textSize => 'Tekstgrootte';
	@override String get textSizeHint => 'Direct zichtbaar in beeld';
	@override String get textSizeExtraSmall => 'Extra klein';
	@override String get textSizeSmall => 'Klein';
	@override String get textSizeNormal => 'Normaal';
	@override String get textSizeLarge => 'Groot';
	@override String get textSizeExtraLarge => 'Extra groot';
	@override String get background => 'Achtergrond';
	@override String get backgroundHint => 'Zwart vlak achter de tekst';
	@override String get allStyleSettings => 'Alle stijlinstellingen';
	@override String get allStyleSettingsPath => 'Mijn Pleya ▸ Instellingen ▸ Ondertitelstijl · kleur, rand, positie, vet';
	@override String get offset => 'Verschuiving';
	@override String get syncStepHint => 'Links en rechts 100 ms per stap · vasthouden blijft stappen';
	@override String get syncKeepsForAllTitles => 'Blijft staan voor alle titels tot je hem terugzet';
	@override String get hint => 'Kiezen past direct toe · Links en rechts stappen een waarde · Menu sluit het paneel';
	@override String get hintBack => 'Menu gaat terug';
	@override String get sleepActive => 'Slaaptimer loopt';
	@override String sleepActiveHint({required Object time, required Object remaining}) => 'Pauzeert om ${time} · nog ${remaining}';
	@override String get sleepAfter => 'Na een tijd';
	@override String get sleepEndOfNextEpisode => 'Einde van de volgende aflevering';
	@override String get shadersNone => 'Geen';
	@override String get hintValueRow => 'Links en rechts stappen de waarde · Select of Menu is klaar';
}

// Path: videoControls.pipErrors
class _TranslationsVideoControlsPipErrorsNl extends TranslationsVideoControlsPipErrorsEn {
	_TranslationsVideoControlsPipErrorsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get androidVersion => 'Vereist Android 8.0 of nieuwer';
	@override String get iosVersion => 'Vereist iOS 15.0 of nieuwer';
	@override String get permissionDisabled => 'Picture-in-picture is uitgeschakeld. Schakel het in via systeeminstellingen.';
	@override String get notSupported => 'Dit apparaat ondersteunt geen beeld-in-beeld modus';
	@override String get voSwitchFailed => 'Kan video-uitvoer niet wisselen voor beeld-in-beeld';
	@override String get failed => 'Beeld-in-beeld kon niet worden gestart';
	@override String get unknown => 'Er is een fout opgetreden';
}

// Path: discover.watchedAgo
class _TranslationsDiscoverWatchedAgoNl extends TranslationsDiscoverWatchedAgoEn {
	_TranslationsDiscoverWatchedAgoNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get today => 'vandaag';
	@override String get yesterday => 'gisteren';
	@override String days({required Object count}) => '${count} dagen geleden';
	@override String weeks({required Object count}) => '${count} weken geleden';
	@override String months({required Object count}) => '${count} maanden geleden';
}

// Path: libraries.tabs
class _TranslationsLibrariesTabsNl extends TranslationsLibrariesTabsEn {
	_TranslationsLibrariesTabsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get recommended => 'Aanbevolen';
	@override String get browse => 'Bladeren';
	@override String get collections => 'Collecties';
	@override String get playlists => 'Afspeellijsten';
}

// Path: libraries.groupings
class _TranslationsLibrariesGroupingsNl extends TranslationsLibrariesGroupingsEn {
	_TranslationsLibrariesGroupingsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Groepering';
	@override String get all => 'Alles';
	@override String get movies => 'Films';
	@override String get shows => 'Series';
	@override String get seasons => 'Seizoenen';
	@override String get episodes => 'Afleveringen';
	@override String get folders => 'Mappen';
}

// Path: libraries.filterCategories
class _TranslationsLibrariesFilterCategoriesNl extends TranslationsLibrariesFilterCategoriesEn {
	_TranslationsLibrariesFilterCategoriesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get genre => 'Genre';
	@override String get audioLanguage => 'Audiotaal';
	@override String get year => 'Jaar';
	@override String get contentRating => 'Leeftijdsclassificatie';
	@override String get tag => 'Tag';
	@override String get unwatched => 'Onbekeken';
	@override String get resolution => 'Resolutie';
}

// Path: libraries.sortLabels
class _TranslationsLibrariesSortLabelsNl extends TranslationsLibrariesSortLabelsEn {
	_TranslationsLibrariesSortLabelsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Titel';
	@override String get dateAdded => 'Toegevoegd op';
	@override String get releaseDate => 'Uitgavedatum';
	@override String get rating => 'Beoordeling';
	@override String get communityRating => 'Communitybeoordeling';
	@override String get criticRating => 'Criticusbeoordeling';
	@override String get userRating => 'Gebruikersbeoordeling';
	@override String get lastPlayed => 'Laatst afgespeeld';
	@override String get datePlayed => 'Afspeeldatum';
	@override String get playCount => 'Aantal afspelingen';
	@override String get productionYear => 'Productiejaar';
	@override String get runtime => 'Speelduur';
	@override String get officialRating => 'Officiële beoordeling';
	@override String get premiereDate => 'Premièredatum';
	@override String get startDate => 'Begindatum';
	@override String get airTime => 'Uitzendtijd';
	@override String get studio => 'Studio';
	@override String get random => 'Willekeurig';
	@override String get dateShared => 'Gedeeld op';
	@override String get latestEpisodeAirDate => 'Laatste afleveringsuitzending';
	@override String get lastEpisodeDateAdded => 'Datum laatst toegevoegde aflevering';
}

// Path: watchlist.rail
class _TranslationsWatchlistRailNl extends TranslationsWatchlistRailEn {
	_TranslationsWatchlistRailNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get kind => 'Soort';
	@override String get availability => 'Beschikbaarheid';
}

// Path: companionRemote.session
class _TranslationsCompanionRemoteSessionNl extends TranslationsCompanionRemoteSessionEn {
	_TranslationsCompanionRemoteSessionNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get startingServer => 'Externe server starten...';
	@override String get failedToCreate => 'Kan externe server niet starten:';
	@override String get hostAddress => 'Hostadres';
	@override String get connected => 'Verbonden';
	@override String get serverRunning => 'Externe server actief';
	@override String get serverStopped => 'Externe server gestopt';
	@override String get serverRunningDescription => 'Mobiele apparaten op je netwerk kunnen met deze app verbinden';
	@override String get serverStoppedDescription => 'Start de server om mobiele apparaten te laten verbinden';
	@override String get usePhoneToControl => 'Gebruik je mobiele apparaat om deze app te bedienen';
	@override String get startServer => 'Server starten';
	@override String get stopServer => 'Server stoppen';
	@override String get minimize => 'Minimaliseren';
}

// Path: companionRemote.pairing
class _TranslationsCompanionRemotePairingNl extends TranslationsCompanionRemotePairingEn {
	_TranslationsCompanionRemotePairingNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get discoveryDescription => 'Pleya-apparaten met hetzelfde account bij Plex, Jellyfin of Pleya Server verschijnen hier';
	@override String get hostAddressHint => '192.168.1.100:48632';
	@override String get connecting => 'Verbinden...';
	@override String get searchingForDevices => 'Apparaten zoeken...';
	@override String get noDevicesFound => 'Geen apparaten gevonden op je netwerk';
	@override String get noDevicesHint => 'Open Pleya op een Apple TV of computer en gebruik dezelfde wifi';
	@override String get availableDevices => 'Beschikbare apparaten';
	@override String get manualConnection => 'Handmatige verbinding';
	@override String get cryptoInitFailed => 'Kon geen beveiligde verbinding starten. Dit profiel heeft een account bij Plex, Jellyfin of Pleya Server nodig. Een Pleya Server moet ook bereikbaar zijn.';
	@override String get validationHostRequired => 'Voer het hostadres in';
	@override String get validationHostFormat => 'Formaat moet IP:poort zijn (bijv. 192.168.1.100:48632)';
	@override String get connectionTimedOut => 'Verbinding verlopen. Gebruik hetzelfde netwerk op beide apparaten.';
	@override String get sessionNotFound => 'Apparaat niet gevonden. Zorg dat Pleya op de host draait.';
	@override String get authFailed => 'Aanmelden is niet gelukt. Gebruik op beide apparaten hetzelfde account bij Plex, Jellyfin of Pleya Server.';
	@override String get failedToConnect => 'Kan niet verbinden';
}

// Path: companionRemote.remote
class _TranslationsCompanionRemoteRemoteNl extends TranslationsCompanionRemoteRemoteEn {
	_TranslationsCompanionRemoteRemoteNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get disconnectConfirm => 'Wil je de verbinding met de externe sessie verbreken?';
	@override String get reconnecting => 'Opnieuw verbinden...';
	@override String attemptOf({required Object current}) => 'Poging ${current} van 5';
	@override String get retryNow => 'Nu opnieuw proberen';
	@override String get tabRemote => 'Afstandsbediening';
	@override String get tabPlay => 'Afspelen';
	@override String get tabMore => 'Meer';
	@override String get menu => 'Menu';
	@override String get tabNavigation => 'Tabnavigatie';
	@override String get tabDiscover => 'Ontdekken';
	@override String get tabLibraries => 'Bibliotheken';
	@override String get tabSearch => 'Zoeken';
	@override String get tabDownloads => 'Downloads';
	@override String get tabSettings => 'Instellingen';
	@override String get previous => 'Vorige';
	@override String get playPause => 'Afspelen/Pauzeren';
	@override String get next => 'Volgende';
	@override String get seekBack => 'Terugspoelen';
	@override String get stop => 'Stoppen';
	@override String get seekForward => 'Vooruitspoelen';
	@override String get volume => 'Volume';
	@override String get volumeDown => 'Omlaag';
	@override String get volumeUp => 'Omhoog';
	@override String get fullscreen => 'Volledig scherm';
	@override String get subtitles => 'Ondertitels';
	@override String get audio => 'Audio';
	@override String get searchHint => 'Zoeken op desktop...';
}

// Path: companionRemote.errors
class _TranslationsCompanionRemoteErrorsNl extends TranslationsCompanionRemoteErrorsEn {
	_TranslationsCompanionRemoteErrorsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get noNetworkInterface => 'Geen netwerkinterface gevonden';
	@override String get authenticationFailed => 'Authenticatie mislukt';
	@override String get joinTimedOut => 'Time-out bij deelnemen aan sessie';
	@override String get failedToConnectAnyAddress => 'Kan met geen enkel adres verbinden';
	@override String connectionLostAfterAttempts({required Object attempts}) => 'Verbinding verloren na ${attempts} pogingen';
	@override String get connectionLost => 'Verbinding verloren';
}

// Path: videoSettings.audioOutputModes
class _TranslationsVideoSettingsAudioOutputModesNl extends TranslationsVideoSettingsAudioOutputModesEn {
	_TranslationsVideoSettingsAudioOutputModesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get auto => 'Automatisch';
	@override String get passthrough => 'Doorvoeren';
	@override String get pcm => 'PCM (decoderen)';
}

// Path: videoSettings.audioOutputDecisions
class _TranslationsVideoSettingsAudioOutputDecisionsNl extends TranslationsVideoSettingsAudioOutputDecisionsEn {
	_TranslationsVideoSettingsAudioOutputDecisionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get passthrough => 'Dolby-doorvoer';
	@override String get pcmMultichannel => 'PCM meerkanaals';
	@override String get pcmStereo => 'PCM stereo';
}

// Path: videoSettings.audioOutputModeDescriptions
class _TranslationsVideoSettingsAudioOutputModeDescriptionsNl extends TranslationsVideoSettingsAudioOutputModeDescriptionsEn {
	_TranslationsVideoSettingsAudioOutputModeDescriptionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get auto => 'Verbreedt naar meerkanaals waar de uitgang dat toelaat; stuurt nooit een bitstream';
	@override String get passthrough => 'Stuur Dolby altijd onbewerkt naar de ontvanger';
	@override String get pcm => 'Decodeer altijd in de app';
}

// Path: videoSettings.audioOutputRendering
class _TranslationsVideoSettingsAudioOutputRenderingNl extends TranslationsVideoSettingsAudioOutputRenderingEn {
	_TranslationsVideoSettingsAudioOutputRenderingNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get monoStereo => 'Stereo';
	@override String get surround => 'Surround';
	@override String get spatialAudio => 'Spatial Audio';
	@override String get dolbyAudio => 'Dolby Audio';
	@override String get dolbyAtmos => 'Dolby Atmos';
}

// Path: videoSettings.audioPriorities
class _TranslationsVideoSettingsAudioPrioritiesNl extends TranslationsVideoSettingsAudioPrioritiesEn {
	_TranslationsVideoSettingsAudioPrioritiesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get evenVolume => 'Gelijkmatig volume';
	@override String get originalDolby => 'Originele Dolby Atmos';
}

// Path: trackers.services
class _TranslationsTrackersServicesNl extends TranslationsTrackersServicesEn {
	_TranslationsTrackersServicesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get mal => 'MyAnimeList';
	@override String get anilist => 'AniList';
	@override String get simkl => 'Simkl';
}

// Path: trackers.deviceCode
class _TranslationsTrackersDeviceCodeNl extends TranslationsTrackersDeviceCodeEn {
	_TranslationsTrackersDeviceCodeNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String title({required Object service}) => 'Pleya activeren op ${service}';
	@override String body({required Object url}) => 'Ga naar ${url} en voer deze code in:';
	@override String openToActivate({required Object service}) => 'Open ${service} om te activeren';
	@override String get waitingForAuthorization => 'Wachten op autorisatie…';
	@override String get codeCopied => 'Code gekopieerd';
}

// Path: trackers.oauthProxy
class _TranslationsTrackersOauthProxyNl extends TranslationsTrackersOauthProxyEn {
	_TranslationsTrackersOauthProxyNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String title({required Object service}) => 'Aanmelden bij ${service}';
	@override String get body => 'Scan deze QR-code of open de URL op een apparaat.';
	@override String openToSignIn({required Object service}) => '${service} openen om aan te melden';
	@override String get urlCopied => 'URL gekopieerd';
}

// Path: trackers.libraryFilter
class _TranslationsTrackersLibraryFilterNl extends TranslationsTrackersLibraryFilterEn {
	_TranslationsTrackersLibraryFilterNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Bibliotheekfilter';
	@override String get subtitleAllSyncing => 'Alle bibliotheken synchroniseren';
	@override String get subtitleNoneSyncing => 'Niets wordt gesynchroniseerd';
	@override String subtitleBlocked({required Object count}) => '${count} geblokkeerd';
	@override String subtitleAllowed({required Object count}) => '${count} toegestaan';
	@override String get mode => 'Filtermodus';
	@override String get modeBlacklist => 'Zwarte lijst';
	@override String get modeWhitelist => 'Witte lijst';
	@override String get modeHintBlacklist => 'Synchroniseer alle bibliotheken behalve die hieronder aangevinkt zijn.';
	@override String get modeHintWhitelist => 'Synchroniseer alleen de hieronder aangevinkte bibliotheken.';
	@override String get libraries => 'Bibliotheken';
	@override String get noLibraries => 'Geen bibliotheken beschikbaar';
}

// Path: seerr.cockpit
class _TranslationsSeerrCockpitNl extends TranslationsSeerrCockpitEn {
	_TranslationsSeerrCockpitNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get waitingOnYou => 'Wacht op jou';
	@override String get waitingForApproval => 'Wacht op goedkeuring';
	@override String get inProgress => 'Onderweg';
	@override String get handled => 'Afgehandeld';
	@override String get oldestFirst => 'oudste eerst';
	@override String get tilePending => 'wachten op jou';
	@override String get tileInProgress => 'onderweg';
	@override String get tileIssues => 'meldingen open';
	@override String approveSelected({required Object n}) => '${n} goedkeuren';
	@override String approvedMany({required Object n}) => '${n} goedgekeurd';
	@override String approvedSome({required Object ok, required Object failed}) => '${ok} goedgekeurd, ${failed} niet';
	@override String get swipeHint => 'Veeg rechts om goed te keuren, links om af te wijzen';
	@override String get declineConfirm => 'Deze aanvraag afwijzen?';
	@override String select({required Object title}) => '${title} selecteren';
	@override String ageDays({required Object n}) => '${n} d';
	@override String ageHours({required Object n}) => '${n} u';
	@override String ageMinutes({required Object n}) => '${n} m';
	@override String get factSeasons => 'Seizoenen';
	@override String get factQuality => 'Kwaliteit';
	@override String get factRequested => 'Aangevraagd';
	@override String get factInPleya => 'Al in Pleya';
	@override String factLimit({required Object name}) => 'Limiet ${name}';
	@override String limitUsed({required Object used, required Object limit}) => '${used} van ${limit} gebruikt';
	@override String get qualityStandard => 'Standaard';
	@override String get inPleyaNo => 'Nog niet';
	@override String get inPleyaPartly => 'Deels';
	@override String get inPleyaYes => 'Ja';
	@override String get toCheck => 'Nog na te gaan';
}

// Path: unifiedCatalog.sort
class _TranslationsUnifiedCatalogSortNl extends TranslationsUnifiedCatalogSortEn {
	_TranslationsUnifiedCatalogSortNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Sorteren';
	@override String get titleAsc => 'Titel A–Z';
	@override String get titleDesc => 'Titel Z–A';
	@override String get recentlyAdded => 'Recent toegevoegd';
	@override String get oldestAdded => 'Oudst toegevoegd';
	@override String get latestEpisode => 'Nieuwste aflevering';
	@override String get newestRelease => 'Nieuwste release';
	@override String get oldestRelease => 'Oudste release';
	@override String get yearNewest => 'Nieuwste jaar';
	@override String get yearOldest => 'Oudste jaar';
	@override String get recentlyWatched => 'Recent bekeken';
	@override late final _TranslationsUnifiedCatalogSortFieldsNl fields = _TranslationsUnifiedCatalogSortFieldsNl._(_root);
	@override String get pageTitle => 'Sorteren op';
}

// Path: unifiedCatalog.rail
class _TranslationsUnifiedCatalogRailNl extends TranslationsUnifiedCatalogRailEn {
	_TranslationsUnifiedCatalogRailNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get sources => 'Bronnen';
	@override String get noFilters => 'Geen';
	@override String filtersActive({required Object count}) => '${count} actief';
}

// Path: unifiedCatalog.filters
class _TranslationsUnifiedCatalogFiltersNl extends TranslationsUnifiedCatalogFiltersEn {
	_TranslationsUnifiedCatalogFiltersNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Filters';
	@override String get status => 'Status';
	@override String get genre => 'Genre';
	@override String get year => 'Jaar';
	@override String get contentRating => 'Leeftijd';
	@override String get servers => 'Servers';
	@override String get libraries => 'Bibliotheken';
	@override String get apply => 'Toepassen';
	@override String get clearAll => 'Alles wissen';
	@override String get all => 'Alle';
	@override String get unwatched => 'Niet bekeken';
	@override String get inProgress => 'Actief bezig';
	@override String get watched => 'Bekeken';
	@override String get unsupported => 'Niet beschikbaar voor de huidige bronnen';
	@override String get someUnavailable => 'Sommige filters zijn niet beschikbaar voor de geselecteerde bronnen';
	@override String get noValues => 'Niets om uit te kiezen';
	@override String activeCount({required Object count}) => '${count} actief';
	@override String get decade => 'Decennium';
	@override late final _TranslationsUnifiedCatalogFiltersQuickNl quick = _TranslationsUnifiedCatalogFiltersQuickNl._(_root);
	@override String get pageTitle => 'Filteren op';
}

// Path: unifiedCatalog.states
class _TranslationsUnifiedCatalogStatesNl extends TranslationsUnifiedCatalogStatesEn {
	_TranslationsUnifiedCatalogStatesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get emptyTitle => 'Deze catalogus is leeg';
	@override String get emptyBody => 'Geen zichtbare bibliotheek bevat iets voor deze pagina.';
	@override String get filterEmptyTitle => 'Niets voldoet aan deze filters';
	@override String get filterEmptyBody => 'Wis een filter om meer titels te zien.';
	@override String get clearFilters => 'Filters wissen';
	@override String get errorTitle => 'De catalogus kon niet worden geladen';
	@override String get errorBody => 'Geen enkele server antwoordde. Controleer je verbinding en probeer het opnieuw.';
	@override String get partialOne => '1 bibliotheek antwoordde niet';
	@override String partialMany({required Object count}) => '${count} bibliotheken antwoordden niet';
}

// Path: unifiedCatalog.semantics
class _TranslationsUnifiedCatalogSemanticsNl extends TranslationsUnifiedCatalogSemanticsEn {
	_TranslationsUnifiedCatalogSemanticsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get watched => 'Bekeken';
	@override String get inProgress => 'Bezig';
	@override String get loadingMore => 'Meer titels laden';
}

// Path: unifiedCatalog.discovery
class _TranslationsUnifiedCatalogDiscoveryNl extends TranslationsUnifiedCatalogDiscoveryEn {
	_TranslationsUnifiedCatalogDiscoveryNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get allMovies => 'Alle films';
	@override String get allSeries => 'Alle series';
	@override String episodeLabel({required Object season, required Object episode}) => 'S${season} A${episode}';
	@override String get partial => 'Niet alle bronnen antwoordden';
	@override String get emptyTitle => 'Nog niets te ontdekken';
	@override String get emptyBody => 'Geen zichtbare bibliotheek heeft hier iets te tonen.';
	@override late final _TranslationsUnifiedCatalogDiscoverySemanticsNl semantics = _TranslationsUnifiedCatalogDiscoverySemanticsNl._(_root);
}

// Path: unifiedCatalog.home
class _TranslationsUnifiedCatalogHomeNl extends TranslationsUnifiedCatalogHomeEn {
	_TranslationsUnifiedCatalogHomeNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get featured => 'Uitgelicht';
}

// Path: unifiedCatalog.homeRows
class _TranslationsUnifiedCatalogHomeRowsNl extends TranslationsUnifiedCatalogHomeRowsEn {
	_TranslationsUnifiedCatalogHomeRowsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get customize => 'Home aanpassen';
	@override String get customizeSubtitle => 'Verplaats of verberg rijen, of maak er een van een filter';
	@override String get customizeIntro => 'Verplaats, verberg of bewerk je rijen. Uitgelicht en Verder kijken blijven staan waar ze staan.';
	@override String get featured => 'Uitgelicht';
	@override String get alwaysFirst => 'Altijd bovenaan';
	@override String get alwaysSecond => 'Altijd tweede';
	@override String get fixed => 'vast';
	@override String get done => 'Klaar';
	@override String get moveUp => 'Omhoog';
	@override String get moveDown => 'Omlaag';
	@override String get hide => 'Verbergen';
	@override String get show => 'Tonen';
	@override String get edit => 'Bewerken';
	@override String get remove => 'Verwijderen';
	@override String get hiddenNote => 'verborgen';
	@override String get emptyNote => 'leeg';
	@override String get shortRow => 'korte rij';
	@override String get ownRow => 'Eigen rij';
	@override String get pleyaRow => 'Pleya-rij';
	@override String get newRow => 'Nieuwe rij';
	@override String get newRowSubtitle => 'Van een filter op films of series';
	@override String allInCatalog({required Object count, required Object catalog}) => 'Alle ${count}, in ${catalog}';
	@override String get wizardTitle => 'Nieuwe rij';
	@override String get wizardEditTitle => 'Rij bewerken';
	@override String get stepName => 'Naam en soort';
	@override String get stepFilters => 'Filters';
	@override String get stepPreview => 'Voorbeeld';
	@override String get stepNameBody => 'Een rij toont de films of series die aan een filter voldoen.';
	@override String get stepFiltersBody => 'Dezelfde keuzes als in de volledige catalogus. Elke regel opent zijn eigen lijst.';
	@override String get stepPreviewBody => 'Zo komt de rij op Home te staan.';
	@override String get kind => 'Soort';
	@override String get name => 'Naam';
	@override String get nameHint => 'Laat leeg en de naam volgt het filter, en blijft dat volgen.';
	@override String get status => 'Status';
	@override String get genre => 'Genre';
	@override String get year => 'Jaar';
	@override String get sources => 'Bronnen';
	@override String get sorting => 'Sortering';
	@override String get allYears => 'Alle jaren';
	@override String get next => 'Volgende';
	@override String get back => 'Terug';
	@override String get addRow => 'Rij toevoegen';
	@override String get saveRow => 'Rij opslaan';
	@override String get adjustFilters => 'Filters aanpassen';
	@override String get landsBelowContinue => 'Komt direct onder Verder kijken. Je kunt hem daarna verplaatsen in Home aanpassen.';
	@override String get emptyPreviewTitle => 'Niets voldoet aan dit filter';
	@override String get emptyPreviewBody => 'Maak het filter ruimer, of kies een andere sortering.';
	@override String morePosters({required Object count}) => '+${count}';
	@override String get dragIntro => 'Sleep aan het handvat om te verplaatsen. Uitgelicht en Verder kijken blijven staan waar ze staan.';
	@override String get dragIntroTablet => 'Sleep aan het handvat om te verplaatsen. Tik op een eigen rij om hem te bewerken.';
	@override String get dragIntroDesktop => 'Sleep een rij met de muis naar zijn nieuwe plek. Uitgelicht en Verder kijken blijven staan waar ze staan.';
	@override String get sectionFixed => 'Vast';
	@override String get sectionYours => 'Jouw rijen';
	@override String onHomeCount({required Object shown, required Object total}) => '${shown} van ${total} op Home';
	@override String titlesCount({required Object count}) => '${count} titels';
	@override String sourcesCount({required Object count}) => '${count} bronnen';
	@override String get optInNote => 'standaard uit';
	@override String get onlyPlex => 'alleen Plex';
	@override String get hideOnHome => 'Verbergen op Home';
	@override String get showOnHome => 'Tonen op Home';
	@override String allInCatalogMenu({required Object catalog}) => 'Alle in ${catalog}';
	@override String get moreActions => 'Meer acties';
	@override String get dragHandle => 'Verplaatsen';
	@override String rowPosition({required Object position, required Object total}) => 'Rij ${position} van ${total}';
	@override String get removeTitle => 'Rij verwijderen?';
	@override String removeBody({required Object name}) => '${name} verdwijnt van Home. De titels zelf blijven staan. Dit kun je niet ongedaan maken.';
	@override String stepOf({required Object step}) => 'Stap ${step} van 3';
	@override String get close => 'Sluiten';
	@override String editRowTitle({required Object name}) => '${name} bewerken';
	@override String get pickRowToEdit => 'Tik op een eigen rij om hem te bewerken, of maak een nieuwe.';
}

// Path: tvMyPleya.semantics
class _TranslationsTvMyPleyaSemanticsNl extends TranslationsTvMyPleyaSemanticsEn {
	_TranslationsTvMyPleyaSemanticsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String tile({required Object title, required Object subtitle}) => '${title}. ${subtitle}';
	@override String tileWithCount({required Object title, required Object subtitle, required Object count}) => '${title}. ${subtitle}. ${count}';
}

// Path: assistant.household
class _TranslationsAssistantHouseholdNl extends TranslationsAssistantHouseholdEn {
	_TranslationsAssistantHouseholdNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Kinderen in huis';
	@override String get tileNone => 'Nog geen kinderen ingevoerd';
	@override String tileCount({required Object n}) => '${n} kinderen';
	@override String get tileOne => '1 kind';
	@override String get section => 'Kinderen';
	@override String count({required Object n}) => '${n} kinderen';
	@override String get countOne => '1 kind';
	@override String get add => 'Kind toevoegen';
	@override String get edit => 'Kind bewerken';
	@override String get note => 'Alleen op dit toestel. Big P gebruikt dit om voorstellen voor je kinderen te filteren, op elk profiel. De namen gaan nooit naar het AI-model, alleen de leeftijd van het jongste kind.';
	@override String get emptyTitle => 'Nog geen kinderen';
	@override String get name => 'Naam';
	@override String get birth => 'Geboortemaand';
	@override String get month => 'Maand';
	@override String get year => 'Jaar';
	@override String ageYears({required Object n}) => '${n} jaar';
	@override String ageMonths({required Object n}) => '${n} maanden';
	@override String get ageNewborn => 'Pas geboren';
	@override String get ageIgnored => 'Telt niet meer mee';
	@override String preview({required Object age}) => 'Wordt nu ${age}';
	@override String get save => 'Bewaar';
	@override String get delete => 'Verwijderen';
	@override String deleteTitle({required Object name}) => '${name} verwijderen?';
	@override String get deleteBody => 'Big P filtert daarna niet meer op dit kind.';
	@override String get deleteLast => 'Big P vraagt de kinderen daarna opnieuw als je naar je kinderen vraagt.';
	@override String get limit => 'Maximaal 8 kinderen.';
	@override String get tvHint => 'Omhoog en omlaag kiest. Rechts gaat naar het jaar, OK naar Bewaar.';
	@override String get cardTitle => 'Voor welke kinderen?';
	@override String get cardBody => 'Voeg ze één keer toe. Dan filtert Big P hiermee op elk profiel. Namen en maanden blijven op dit toestel. Het AI-model krijgt alleen de leeftijd van het jongste kind.';
	@override String get cardFull => 'Er staan al 8 kinderen in huis. Pas ze aan bij Instellingen > Big P > Kinderen in huis.';
	@override String get addAnother => 'Nog een kind toevoegen';
	@override String get saveAndSearch => 'Bewaar en zoek verder';
	@override List<String> get months => [
		'januari',
		'februari',
		'maart',
		'april',
		'mei',
		'juni',
		'juli',
		'augustus',
		'september',
		'oktober',
		'november',
		'december',
	];
}

// Path: assistant.kids
class _TranslationsAssistantKidsNl extends TranslationsAssistantKidsEn {
	_TranslationsAssistantKidsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get agesFirst => 'Ik moet eerst weten hoe oud de kinderen zijn.';
	@override String get householdFirst => 'Ik weet nog niet welke kinderen je bedoelt en hoe oud ze zijn, dus ik laat geen titels zien.';
	@override String get noFit => 'Ik heb geen titel die bij de leeftijd van de kinderen past. Vraag het me anders.';
	@override String get header => 'Pleya vraagt';
	@override String get title => 'Hoe oud zijn de kinderen?';
	@override String get body => 'Zo houd ik de titels passend. Dit blijft op dit toestel en alleen bij dit profiel.';
	@override String age({required Object age}) => '${age} jaar';
	@override String get save => 'Bewaar en zoek verder';
}

// Path: assistant.memory
class _TranslationsAssistantMemoryNl extends TranslationsAssistantMemoryEn {
	_TranslationsAssistantMemoryNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String stored({required Object value}) => 'Onthouden: ${value}.';
	@override String replaced({required Object value}) => 'Vervangen door: ${value}.';
	@override String forgotten({required Object value}) => 'Vergeten: ${value}.';
	@override String get failed => 'Dat is niet gelukt. Er is niets gewijzigd.';
	@override String get profileChanged => 'Dit voorstel hoorde bij een ander profiel. Er is niets gewijzigd.';
	@override String get off => 'Het geheugen staat uit. Er is niets gewijzigd.';
	@override String get changed => 'Deze herinnering is intussen gewijzigd. Er is niets aangepast.';
	@override String get kids => 'Dit is nu een kinderprofiel. Big P gebruikt daar geen geheugen; er is niets gewijzigd.';
	@override String get storyAsk => 'Onthouden en een verhaalvraag gaan niet in één keer. Wil je dit onthouden?';
	@override String get storyOnly => 'Onthouden en een verhaalvraag gaan niet in één keer. Stel ze los van elkaar.';
	@override String get refusedAges => 'Leeftijden van kinderen onthoud ik hier niet. Die stel je in bij Kinderprofiel.';
	@override String get refusedLanguage => 'Een taalvoorkeur onthoud ik hier niet. Die stel je in bij de taalinstellingen, onder Taal en ondertitels.';
	@override String refusedTooLong({required Object max}) => 'Dat is te lang om te onthouden. Een herinnering is één zin van hoogstens ${max} tekens.';
	@override String get refusedFull => 'Het geheugen is vol. Verwijder eerst een herinnering, dan kan ik dit onthouden.';
	@override String get notStored => 'Dat heb ik niet onthouden. Er is niets opgeslagen.';
	@override String get alreadyStored => 'Dat stond al in je geheugen.';
	@override String get view => 'Bekijk geheugen';
	@override late final _TranslationsAssistantMemoryCardNl card = _TranslationsAssistantMemoryCardNl._(_root);
	@override late final _TranslationsAssistantMemoryCategoriesNl categories = _TranslationsAssistantMemoryCategoriesNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenNl screen = _TranslationsAssistantMemoryScreenNl._(_root);
	@override late final _TranslationsAssistantMemorySyncNl sync = _TranslationsAssistantMemorySyncNl._(_root);
}

// Path: assistant.mobile
class _TranslationsAssistantMobileNl extends TranslationsAssistantMobileEn {
	_TranslationsAssistantMobileNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String greeting({required Object name}) => 'Hoi ${name}, wat zoeken we?';
	@override String get noModelTitle => 'Ik heb nog geen brein.';
	@override String get noModelBody => 'Kies een taalmodel, dan zoek ik films, vraag ik titels aan en regel ik je servers.';
	@override String get setup => 'Model instellen';
	@override String get icloudNote => 'Je instelling gaat via je iCloud-sleutelhanger mee naar je iPad en Apple TV.';
	@override String get listening => 'Ik luister…';
	@override String get listeningHint => 'Spreek je vraag in, of typ hem.';
	@override String get askFurther => 'Vraag verder';
	@override String moreTitles({required Object n}) => 'Nog ${n} titels';
	@override String get searchAsk => 'Vraag het Big P';
	@override String get faceButton => 'Big P oproepen';
	@override String get notConfirmedYet => 'Kies eerst: bevestigen of annuleren.';
	@override String get newConversation => 'Nieuw gesprek';
	@override String get newConversationShort => 'Nieuw';
}

// Path: assistant.locked
class _TranslationsAssistantLockedNl extends TranslationsAssistantLockedEn {
	_TranslationsAssistantLockedNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get badge => 'Niet beschikbaar op dit account';
	@override String get title => 'Big P staat voor dit account nog niet aan';
	@override String get body => 'Met Big P vraag je Pleya om beheertaken uit te voeren, zoals een bibliotheek scannen of een gebruiker aanmaken. Het is een functie van Pleya die op dit account nog niet beschikbaar is.';
	@override String get note => 'Je kunt hem hier niet aanzetten of kopen. Zodra je account toegang heeft, opent deze tegel het vraagscherm.';
	@override String get back => 'Terug naar Mijn Pleya';
}

// Path: assistant.setup
class _TranslationsAssistantSetupNl extends TranslationsAssistantSetupEn {
	_TranslationsAssistantSetupNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get badge => 'Nog niet ingesteld';
	@override String get title => 'Om Big P te gebruiken moet je eerst een AI-provider instellen.';
	@override String get body => 'Big P stuurt je vraag naar een taalmodel om te begrijpen wat je bedoelt. Pleya controleert je rechten, vraagt bevestiging bij gevoelige acties en voert ze zelf uit.';
	@override String get action => 'Big P instellen';
	@override String get back => 'Terug';
}

// Path: assistant.idle
class _TranslationsAssistantIdleNl extends TranslationsAssistantIdleEn {
	_TranslationsAssistantIdleNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String greeting({required Object name}) => 'Hoi ${name}, wat moet er gebeuren?';
	@override String status({required Object servers}) => 'Klaar voor je vraag · ${servers}';
	@override String get ask => 'Vraag Big P';
	@override String get examplesHeader => 'Bijvoorbeeld';
}

// Path: assistant.examples
class _TranslationsAssistantExamplesNl extends TranslationsAssistantExamplesEn {
	_TranslationsAssistantExamplesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override List<String> get tonight => [
		'Wat uit mijn bibliotheek kan ik vanavond kijken?',
		'Kies een komedie uit mijn bibliotheek voor vanavond.',
		'Zoek een spannende film in mijn bibliotheek voor vanavond.',
	];
	@override List<String> get startSeries => [
		'Welke serie in mijn bibliotheek kan ik vanavond beginnen?',
	];
	@override List<String> get forKids => [
		'Heb ik iets voor de kinderen?',
	];
	@override List<String> get unwatched => [
		'Welke films in mijn bibliotheek heb ik nog niet gezien?',
		'Welke films staan al lang ongezien in mijn bibliotheek?',
	];
	@override List<String> get recentlyAdded => [
		'Wat is er deze week toegevoegd?',
		'Welke series zijn onlangs toegevoegd?',
	];
	@override List<String> get describe => [
		'Zoek een film over de ruimte.',
		'Ik wil een trage detectiveserie voor een regenachtige zondag.',
	];
	@override List<String> get trending => [
		'Wat is er nu populair?',
		'Welke nieuwe films zijn populair die ik nog niet heb?',
	];
	@override List<String> get request => [
		'Welke thrillers van dit jaar kan ik aan mijn bibliotheek toevoegen?',
		'Zoek een sciencefictionserie die het aanvragen waard is.',
	];
	@override List<String> get trakt => [
		'Welke titels van mijn Trakt-kijklijst kan ik hier vanavond kijken?',
	];
	@override List<String> get history => [
		'Wat heb ik de laatste tijd gekeken?',
		'Geef me een tip op basis van wat ik heb gekeken.',
	];
	@override List<String> get memory => [
		'Wat herinner je je over mij?',
	];
	@override List<String> get watchStats => [
		'Wie heeft deze week het meest gekeken?',
		'Wie kijkt er nu?',
	];
	@override List<String> get together => [
		'Wat kan ik vanavond met mijn gezin kijken?',
	];
	@override List<String> get servers => [
		'Welke van mijn servers zijn online?',
	];
	@override List<String> get jobs => [
		'Welke taken lopen er nu op mijn servers?',
	];
	@override List<String> get retryJobs => [
		'Welke taken zijn vandaag mislukt op mijn servers? Start ze opnieuw.',
	];
	@override List<String> get users => [
		'Wie heeft toegang tot mijn servers?',
	];
	@override List<String> get compare => [
		'Welke films ontbreken tussen mijn servers?',
	];
	@override List<String> get doctor => [
		'Controleer mijn bibliotheek op ontbrekende afleveringen.',
		'Controleer mijn bibliotheek op dubbele films.',
	];
	@override List<String> get homeRow => [
		'Maak een Home-rij met actiefilms uit de jaren negentig.',
	];
	@override List<String> get scan => [
		'Scan alle filmbibliotheken op al mijn servers.',
	];
	@override List<String> get playback => [
		'Waarom hapert deze stream?',
	];
}

// Path: assistant.listening
class _TranslationsAssistantListeningNl extends TranslationsAssistantListeningEn {
	_TranslationsAssistantListeningNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Ik luister…';
	@override String get body => 'Spreek je vraag in.';
	@override String get failed => 'Tekstinvoer mislukt. Probeer opnieuw.';
}

// Path: assistant.working
class _TranslationsAssistantWorkingNl extends TranslationsAssistantWorkingEn {
	_TranslationsAssistantWorkingNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get status => 'Even kijken…';
	@override String get busy => 'Bezig met je vraag…';
	@override String get stillChecking => 'Tot nu toe gevonden. Big P controleert nog…';
}

// Path: assistant.steps
class _TranslationsAssistantStepsNl extends TranslationsAssistantStepsEn {
	_TranslationsAssistantStepsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String withServer({required Object server, required Object step}) => '${server} · ${step}';
	@override String get listServers => 'Servers controleren';
	@override String get listLibraries => 'Bibliotheken ophalen';
	@override String get findMedia => 'Titel zoeken';
	@override String get listJobs => 'Taken ophalen';
	@override String get listUsers => 'Gebruikers ophalen';
	@override String get scanLibrary => 'Bibliotheek scannen';
	@override String get refreshMetadata => 'Metadata vernieuwen';
	@override String get cancelJob => 'Taak stoppen';
	@override String get retryJob => 'Taak opnieuw starten';
	@override String get createUser => 'Gebruiker aanmaken';
	@override String get setUserLibraryAccess => 'Toegang instellen';
	@override String get removeUser => 'Gebruiker verwijderen';
	@override String get searchCatalog => 'Catalogus doorzoeken';
	@override String get createHomeRow => 'Rij op het beginscherm maken';
	@override String get createCollection => 'Collectie maken';
	@override String get compareServers => 'Servers vergelijken';
	@override String get watchStats => 'Kijkcijfers ophalen';
	@override String get myWatching => 'Jouw kijkgeschiedenis bekijken';
	@override String get traktWatchlist => 'Jouw Trakt-watchlist bekijken';
	@override String get recommendTogether => 'Zoeken wat jullie allebei leuk vinden';
	@override String get requestStatus => 'Status van aanvragen bekijken';
	@override String get diagnosePlayback => 'Afspelen onderzoeken';
	@override String get changePlayback => 'Afspelen aanpassen';
	@override String get diagnoseLibrary => 'Bibliotheek onderzoeken';
	@override String get trendingTitles => 'Kijken wat nu populair is';
	@override String get similarTitles => 'Vergelijkbare titels zoeken';
	@override String get downloadNext => 'Volgende afleveringen downloaden';
	@override String get findSubtitles => 'Ondertitels zoeken';
	@override String get downloadSubtitle => 'Ondertitel downloaden';
	@override String get findRequestTitle => 'Seerr doorzoeken';
	@override String get discoverRequestTitles => 'Passende titels zoeken';
	@override String get requestTitle => 'Titel aanvragen';
	@override String get findTitle => 'Titel op beschrijving zoeken';
	@override String get recallMemory => 'Geheugen raadplegen';
	@override String get rememberFact => 'Herinnering klaarzetten';
	@override String get forgetFact => 'Vergeten klaarzetten';
	@override String get fallback => 'Bezig';
}

// Path: assistant.jobs
class _TranslationsAssistantJobsNl extends TranslationsAssistantJobsEn {
	_TranslationsAssistantJobsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override late final _TranslationsAssistantJobsScanLibraryNl scanLibrary = _TranslationsAssistantJobsScanLibraryNl._(_root);
	@override late final _TranslationsAssistantJobsRetryJobNl retryJob = _TranslationsAssistantJobsRetryJobNl._(_root);
	@override late final _TranslationsAssistantJobsKindsNl kinds = _TranslationsAssistantJobsKindsNl._(_root);
}

// Path: assistant.result
class _TranslationsAssistantResultNl extends TranslationsAssistantResultEn {
	_TranslationsAssistantResultNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get doneBy => 'Uitgevoerd door Pleya';
	@override String get notDoneBy => 'Niet uitgevoerd door Pleya';
	@override String get done => 'Klaar';
	@override String get cancel => 'Annuleren';
}

// Path: assistant.actions
class _TranslationsAssistantActionsNl extends TranslationsAssistantActionsEn {
	_TranslationsAssistantActionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get scanLibrary => 'Scan gestart';
	@override String get refreshMetadata => 'Metadata vernieuwen gestart';
	@override String get cancelJob => 'Taak gestopt';
	@override String get retryJob => 'Taak opnieuw gestart';
	@override String get createUser => 'Gebruiker aangemaakt';
	@override String get setLibraryAccess => 'Toegang aangepast';
	@override String get removeUser => 'Gebruiker verwijderd';
	@override String get createHomeRow => 'Rij aangemaakt';
	@override String get createCollection => 'Collectie aangemaakt';
	@override String get requestTitle => 'Aanvraag verstuurd';
	@override String get downloadEpisodes => 'Download gestart';
	@override String get downloadSubtitle => 'Ondertitel gedownload';
	@override String get changePlayback => 'Afspelen aangepast';
}

// Path: assistant.confirm
class _TranslationsAssistantConfirmNl extends TranslationsAssistantConfirmEn {
	_TranslationsAssistantConfirmNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get header => 'Pleya vraagt bevestiging';
	@override late final _TranslationsAssistantConfirmTitlesNl titles = _TranslationsAssistantConfirmTitlesNl._(_root);
	@override String get user => 'Gebruiker';
	@override String get server => 'Server';
	@override String get access => 'Toegang';
	@override String get allLibraries => 'Alle bibliotheken';
	@override String get titlesLabel => 'Titels';
	@override String get admin => 'Beheerder';
	@override String get yes => 'Ja';
	@override String get no => 'Nee';
	@override String get password => 'Wachtwoord';
	@override String get passwordPlaceholder => 'Kies een wachtwoord';
	@override String get passwordNote => 'Dit wachtwoord gaat niet naar Big P en niet naar de AI-provider.';
	@override String get approve => 'Bevestigen';
	@override String get create => 'Aanmaken';
}

// Path: assistant.notes
class _TranslationsAssistantNotesNl extends TranslationsAssistantNotesEn {
	_TranslationsAssistantNotesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get plexManagedHomeUser => 'Beheerde Plex Home-gebruiker, met een share op deze server.';
	@override String get plexShare => 'Een share op deze Plex-server.';
	@override String get plexHomeMember => 'Lid van je Plex Home. Alleen de share op deze server verandert.';
	@override String get replacesAllAccess => 'Vervangt alle bestaande toegang van deze gebruiker op deze server.';
}

// Path: assistant.ends
class _TranslationsAssistantEndsNl extends TranslationsAssistantEndsEn {
	_TranslationsAssistantEndsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get noTools => 'Big P kan nu niets doen op je servers.';
	@override String get toolsUnsupported => 'Dit model kan geen tools gebruiken. Kies een ander model bij de instellingen van Big P.';
	@override String get stepLimit => 'Dit kostte te veel stappen. Probeer een kortere vraag.';
	@override String get notEntitled => 'Big P is niet beschikbaar op dit account.';
	@override String get providerUnauthorized => 'De AI-provider weigert de sleutel. Controleer hem bij de instellingen van Big P.';
	@override String get providerUnreachable => 'De AI-provider is niet bereikbaar.';
	@override String get providerTimeout => 'De AI-provider antwoordde niet op tijd.';
	@override String get providerBadResponse => 'De AI-provider gaf een onverwacht antwoord.';
	@override String get nothingChanged => 'Er is niets veranderd.';
	@override String get modelMissing => 'Het gekozen model is er niet meer, kies een ander in Big P instellen.';
	@override String get sourceChanged => 'Je profiel of serververbinding is gewijzigd. Voer de controle opnieuw uit.';
	@override String get librariesLoading => 'De bibliotheken worden nog geladen. Probeer het zo opnieuw.';
	@override String get unknownLibrary => 'Die bibliotheek ken ik niet.';
	@override String get operationUnavailable => 'Deze opdracht kon niet worden uitgevoerd met de beschikbare serverfuncties.';
	@override String get permissionDenied => 'Je hebt geen toestemming voor deze beheeropdracht op de server.';
	@override String get malformedToolCall => 'Dat ging mis bij het opzoeken. Probeer het nog eens.';
	@override String get checkLimit => 'De controle haalde zijn limiet voordat alles was bekeken. Vraag naar een kleiner deel van de bibliotheek.';
}

// Path: assistant.settings
class _TranslationsAssistantSettingsNl extends TranslationsAssistantSettingsEn {
	_TranslationsAssistantSettingsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Big P instellen';
	@override String get providerHeading => 'Kies waar Big P zijn taalmodel vandaan haalt';
	@override String get ollamaServer => 'Ollama-server';
	@override String get ollamaServerDescription => 'Draait in je eigen netwerk, bijvoorbeeld op je NAS.';
	@override String get ollamaCloud => 'Ollama Cloud';
	@override String get ollamaCloudDescription => 'Modellen die Ollama voor je draait.';
	@override String get openRouter => 'OpenRouter';
	@override String get openRouterDescription => 'Eén sleutel voor modellen van verschillende aanbieders.';
	@override String get needsAddress => 'Adres van de server';
	@override String get needsKey => 'API-sleutel';
	@override String get dataNote => 'Naar de provider gaan je vraag en de namen van bibliotheken, servers en gebruikers die nodig zijn om hem te beantwoorden. Wachtwoorden en tokens blijven in Pleya.';
	@override String get serverUrl => 'Adres van de server';
	@override String get serverUrlHint => 'http://192.168.1.10:11434';
	@override String get headerName => 'Naam extra header (optioneel)';
	@override String get headerValue => 'Waarde extra header';
	@override String get headerHelp => 'Alleen nodig als de server achter een reverse proxy staat die een eigen header vraagt.';
	@override String get apiKey => 'API-sleutel';
	@override String get fetchModels => 'Modellen ophalen';
	@override String get modelsHeading => 'Kies een model';
	@override String get modelsHelp => 'Je ziet alleen modellen die tools kunnen gebruiken.';
	@override String get noToolModels => 'Geen enkel model hier kan tools gebruiken. Installeer of kies er een dat het wel kan.';
	@override String get test => 'Test verbinding';
	@override String testOk({required Object model}) => 'Verbinding werkt met ${model}';
	@override String get modelMissing => 'Het gekozen model is niet meer beschikbaar.';
	@override String get save => 'Opslaan';
	@override String get change => 'Wijzigen';
	@override String get disable => 'Big P uitschakelen';
	@override String get disableConfirm => 'Big P uitschakelen?';
	@override String get disableBody => 'De provider en de sleutel worden van dit apparaat verwijderd. Je kunt Big P altijd opnieuw instellen.';
	@override String get unreadableTitle => 'Big P-instelling vervangen?';
	@override String get unreadableBody => 'Je iCloud-sleutelhanger heeft een Big P-instelling van een nieuwere Pleya op een ander apparaat. Deze versie kan die niet lezen. Vervangen wijzigt de instelling op al je apparaten.';
	@override String get replace => 'Vervangen';
	@override String get currentModel => 'Model';
	@override String get keyStored => 'Opgeslagen, verborgen';
	@override String get errorUrlInvalid => 'Vul een adres in dat begint met http:// of https://.';
	@override String get errorHeaderInvalid => 'Deze headernaam of -waarde is niet geldig.';
	@override String get errorKeyRequired => 'Vul de API-sleutel in.';
	@override String get errorUnauthorized => 'De sleutel is geweigerd.';
	@override String get errorUnreachable => 'Server niet bereikbaar. Controleer het adres en, bij https, het certificaat.';
	@override String get errorTimeout => 'De server antwoordde niet op tijd.';
	@override String get errorToolsUnsupported => 'Dit model kan geen tools gebruiken.';
	@override String get errorBadResponse => 'Onverwacht antwoord van de server. Controleer het adres.';
	@override String get refreshModels => 'Vernieuwen';
	@override String showMore({required Object count}) => 'Meer tonen (${count})';
	@override String get updatedToday => 'Vandaag bijgewerkt';
	@override String updatedDays({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: 'Gisteren bijgewerkt',
		other: '${n} dagen geleden bijgewerkt',
	);
	@override String updatedMonths({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: 'Een maand geleden bijgewerkt',
		other: '${n} maanden geleden bijgewerkt',
	);
	@override String updatedYears({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: 'Een jaar geleden bijgewerkt',
		other: '${n} jaar geleden bijgewerkt',
	);
	@override String contextLength({required Object size}) => '${size} context';
	@override String get priceFree => 'Gratis';
	@override String get priceLow => 'Goedkoop';
	@override String get priceMedium => 'Gemiddelde prijs';
	@override String get priceHigh => 'Duur';
	@override String savedModelGone({required Object model}) => '${model} wordt niet meer aangeboden. Kies hieronder een ander model.';
	@override String get updateModel => 'Model bijwerken';
	@override String updating({required Object status}) => 'Bijwerken: ${status}';
	@override String updateDone({required Object model}) => '${model} is bijgewerkt';
	@override String get pullErrorUnknown => 'Ollama heeft dit model niet meer in de bibliotheek. Kies een ander model.';
	@override String get pullErrorDisk => 'Te weinig schijfruimte op de server om het model bij te werken.';
	@override String pullErrorFailed({required Object reason}) => 'Model bijwerken mislukt: ${reason}';
	@override String get webSearch => 'Zoeken op internet';
	@override String get ollamaWebKey => 'ollama.com-sleutel voor zoeken op internet (optioneel)';
	@override String get ollamaWebKeyHelp => 'Zonder deze sleutel zoekt Big P alleen op Wikipedia.';
	@override String get webSearchNoteServer => 'Staat standaard uit, zodat alles in je eigen netwerk blijft. Zet je hem aan, dan gaat de omschrijving van een titel die je zoekt naar Wikipedia en, met een ollama.com-sleutel, naar de zoekdienst van Ollama.';
	@override String get webSearchNoteCloud => 'De omschrijving van een titel die je zoekt gaat naar Wikipedia en de zoekdienst van Ollama.';
	@override String get webSearchNoteOpenRouter => 'De omschrijving van een titel die je zoekt gaat naar Wikipedia en de zoekfunctie van OpenRouter. Die kost ongeveer 0,005 tot 0,007 dollar per zoekopdracht.';
	@override String get voice => 'Stem van Big P';
	@override String get voiceNote => 'Korte gesproken reacties. Nooit tijdens dicteren of kijken.';
	@override String get factsOnline => 'Online informatie aanvullen';
	@override String get factsOnlineNote => 'Big P vult dan leeftijdsclassificatie, genres, speelduur, cast, score en streamingdiensten van een titel aan via TMDB, Trakt, TVmaze en Wikidata. Daarvoor gaan alleen de titel of de id\'s van die titel naar die diensten, nooit je account of profiel. Staat de schakelaar uit, dan gebruikt Big P alleen je server en Seerr.';
	@override String get tmdbKey => 'Eigen TMDB-sleutel';
	@override String get tmdbKeyHelp => 'Gratis aan te vragen op themoviedb.org (Instellingen > API). Plak de \'API Read Access Token\'. Seerr heeft zijn eigen TMDB, dus zonder sleutel werkt Big P ook, met minder details.';
	@override String get tmdbKeyStored => 'Sleutel opgeslagen';
	@override String get tmdbKeySave => 'Sleutel opslaan';
	@override String get tmdbKeyClear => 'Sleutel wissen';
	@override String get kidsAges => 'Leeftijden kinderen (dit profiel)';
	@override String get kidsAgesNone => 'Niet ingesteld';
	@override String get kidsAgesClear => 'Leeftijden wissen';
	@override String kidsAgesValue({required Object ages}) => '${ages} jaar';
	@override String get kidsProfile => 'Kinderprofiel';
	@override String get kidsProfileNote => 'Big P toont alleen titels die bij de leeftijd van de kinderen passen. Alleen voor dit profiel, alleen op dit toestel.';
	@override String get kidsProfileLocked => 'Plex markeert dit account als beperkt, dus dit staat altijd aan.';
	@override String get kidsProfileNoPin => 'Geen profiel op dit toestel heeft een pincode, dus iedereen kan dit uitzetten.';
	@override String get kidsProfilePinTitle => 'Uitzetten met de pincode van';
}

// Path: assistant.tasks
class _TranslationsAssistantTasksNl extends TranslationsAssistantTasksEn {
	_TranslationsAssistantTasksNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String working({required Object count, required Object done}) => 'Bezig met ${count} taken · ${done} klaar';
	@override String allDone({required Object count}) => '${count} taken zijn klaar.';
	@override String someDone({required Object done, required Object count}) => '${done} van ${count} taken klaar.';
	@override String get queued => 'In de wachtrij';
	@override String get running => 'Bezig';
	@override String get waiting => 'Wacht op bevestiging';
	@override String get completed => 'Klaar';
	@override String get failed => 'Mislukt';
	@override String get cancelled => 'Geannuleerd';
	@override String found({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n,
		one: '1 titel gevonden',
		other: '${n} titels gevonden',
	);
	@override String get choose => 'Kies wat je wilt aanvragen';
	@override String get cancelAll => 'Alles annuleren';
	@override String numbered({required Object n}) => 'Taak ${n}';
	@override String cancelTask({required Object title}) => 'Annuleren: ${title}';
}

// Path: assistant.option
class _TranslationsAssistantOptionNl extends TranslationsAssistantOptionEn {
	_TranslationsAssistantOptionNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get notRequested => 'Aan te vragen';
}

// Path: assistant.displays
class _TranslationsAssistantDisplaysNl extends TranslationsAssistantDisplaysEn {
	_TranslationsAssistantDisplaysNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String missing({required Object count, required Object server, required Object other}) => '${count} titels op ${server} ontbreken op ${other}';
	@override String plays({required Object count}) => '${count}× bekeken';
	@override String noSource({required Object server}) => 'Geen kijkgegevens beschikbaar voor ${server}.';
	@override String playsShort({required Object count}) => '${count}×';
	@override String get watchNow => 'Op dit moment';
	@override String watchDays({required Object n}) => 'Afgelopen ${n} dagen';
	@override String get nobodyNow => 'Er kijkt nu niemand.';
	@override String get noMoviesNow => 'Er wordt nu geen film gekeken.';
	@override String get noShowsNow => 'Er wordt nu geen serie gekeken.';
	@override String kindUnknownNow({required Object count}) => '${count} streams spelen af waarvan deze server het type niet zegt.';
	@override String otherKindNow({required Object count}) => '${count} andere streams spelen nu.';
	@override String get watchNowMovies => 'Films op dit moment';
	@override String get watchNowShows => 'Series op dit moment';
	@override String get nothingWatched => 'In deze periode is niets bekeken.';
	@override String get partialData => 'Niet elke server kon op tijd gelezen worden; dit kan onvolledig zijn.';
	@override String get watchTitle => 'Kijkcijfers';
	@override String get playsTotal => 'keer gekeken';
}

// Path: assistant.clarify
class _TranslationsAssistantClarifyNl extends TranslationsAssistantClarifyEn {
	_TranslationsAssistantClarifyNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get question => 'Bedoel je alleen wat jij hebt gekeken, wat de anderen keken, of wat iedereen keek?';
	@override String get questionHousehold => 'Bedoel je wat de anderen keken, of wat iedereen keek?';
	@override String me({required Object scope}) => 'Wat heb ik${scope} gekeken?';
	@override String meKind({required Object kind, required Object scope}) => 'Welke ${kind} heb ik${scope} gekeken?';
	@override String others({required Object scope}) => 'Wat keken de anderen${scope}?';
	@override String othersKind({required Object kind, required Object scope}) => 'Welke ${kind} keken de anderen${scope}?';
	@override String everyone({required Object scope}) => 'Wat keek iedereen${scope}?';
	@override String everyoneKind({required Object kind, required Object scope}) => 'Welke ${kind} keek iedereen${scope}?';
	@override String get today => ' vandaag';
	@override String get week => ' deze week';
	@override String get month => ' deze maand';
	@override String days({required Object n}) => ' in de laatste ${n} dagen';
	@override String get movies => 'films';
	@override String get shows => 'series';
}

// Path: assistant.followUp
class _TranslationsAssistantFollowUpNl extends TranslationsAssistantFollowUpEn {
	_TranslationsAssistantFollowUpNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get watchNow => 'Wie kijkt er nu?';
	@override String get watchMonth => 'Wie keek het meest de afgelopen 30 dagen?';
	@override String get watchWeek => 'Wie heeft deze week het meest gekeken?';
	@override String get watchToday => 'Wie keek er vandaag?';
	@override String get watchYesterday => 'Wie keek er gisteren?';
	@override List<String> get tonight => [
		'Kies een komedie uit mijn bibliotheek voor vanavond.',
		'Zoek een spannende film in mijn bibliotheek voor vanavond.',
		'Heb ik iets voor de kinderen?',
		'Welke serie in mijn bibliotheek kan ik vanavond beginnen?',
	];
	@override List<String> get recent => [
		'Wat is er onlangs aan mijn bibliotheek toegevoegd?',
		'Welke series zijn onlangs toegevoegd?',
		'Wat is er deze week toegevoegd?',
	];
	@override List<String> get unwatched => [
		'Welke films heb ik nog niet gezien?',
		'Welke films staan al lang ongezien in mijn bibliotheek?',
	];
	@override List<String> get popular => [
		'Welke populaire films heb ik nog niet?',
		'Welke nieuwe films zijn populair die ik nog niet heb?',
	];
	@override String get missingMovies => 'Welke films ontbreken tussen mijn servers?';
	@override String get missingShows => 'Welke series ontbreken tussen mijn servers?';
	@override String get jobs => 'Welke taken lopen er nu op mijn servers?';
	@override String get failedJobs => 'Zijn er vandaag taken mislukt?';
}

// Path: assistant.match
class _TranslationsAssistantMatchNl extends TranslationsAssistantMatchEn {
	_TranslationsAssistantMatchNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String inLibrary({required Object servers}) => 'In je bibliotheek · ${servers}';
	@override String get maybe => 'mogelijk';
	@override String get movie => 'Film';
	@override String get show => 'Serie';
	@override String get episode => 'Aflevering';
	@override String episodeCode({required Object season, required Object episode}) => 'S${season} A${episode}';
	@override String watchOn({required Object services}) => 'Te zien op: ${services}';
	@override String more({required Object count}) => '+${count}';
	@override String get allAges => 'AL';
	@override String score({required Object score}) => 'Score ${score}';
}

// Path: unifiedCatalog.sort.fields
class _TranslationsUnifiedCatalogSortFieldsNl extends TranslationsUnifiedCatalogSortFieldsEn {
	_TranslationsUnifiedCatalogSortFieldsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Titel';
	@override String get year => 'Jaar';
	@override String get releaseDate => 'Releasedatum';
	@override String get criticRating => 'Critici';
	@override String get audienceRating => 'Publiek';
	@override String get userRating => 'Waardering';
	@override String get contentRating => 'Leeftijd';
	@override String get duration => 'Duur';
	@override String get progress => 'Voortgang';
	@override String get plays => 'Afgespeeld';
	@override String get addedAt => 'Toegevoegd';
	@override String get lastContentAdded => 'Nieuwste aflevering';
	@override String get recentlyWatched => 'Bekeken';
	@override String get resolution => 'Resolutie';
}

// Path: unifiedCatalog.filters.quick
class _TranslationsUnifiedCatalogFiltersQuickNl extends TranslationsUnifiedCatalogFiltersQuickEn {
	_TranslationsUnifiedCatalogFiltersQuickNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get all => 'Alles';
	@override String get hdr => 'HDR';
	@override String get dolbyVision => 'Dolby Vision';
	@override String get hdr10Plus => 'HDR10+';
	@override String get atmos => 'Atmos';
	@override String get unwatched => 'Ongekeken';
	@override String get inProgress => 'Bezig';
	@override String get unmatched => 'Niet gekoppeld';
	@override String get duplicates => 'Dubbel';
	@override String get watched => 'Bekeken';
}

// Path: unifiedCatalog.discovery.semantics
class _TranslationsUnifiedCatalogDiscoverySemanticsNl extends TranslationsUnifiedCatalogDiscoverySemanticsEn {
	_TranslationsUnifiedCatalogDiscoverySemanticsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String section({required Object title, required Object count}) => '${title}, ${count} titels';
	@override String position({required Object position, required Object count}) => '${position} van ${count}';
	@override String get viewAllMovies => 'Alle films bekijken, opent de volledige catalogus';
	@override String get viewAllSeries => 'Alle series bekijken, opent de volledige catalogus';
}

// Path: assistant.memory.card
class _TranslationsAssistantMemoryCardNl extends TranslationsAssistantMemoryCardEn {
	_TranslationsAssistantMemoryCardNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get rememberTitle => 'Zal ik dit onthouden?';
	@override String get replaceTitle => 'Zal ik dit vervangen?';
	@override String get forgetTitle => 'Zal ik dit vergeten?';
	@override String get memory => 'Herinnering';
	@override String get category => 'Categorie';
	@override String get disappears => 'Verdwijnt';
	@override String get fresh => 'Nieuw';
	@override String get remember => 'Onthouden';
	@override String get notRemember => 'Niet onthouden';
	@override String get replace => 'Vervangen';
	@override String get notReplace => 'Niet vervangen';
	@override String get forget => 'Vergeten';
	@override String get notForget => 'Niet vergeten';
}

// Path: assistant.memory.categories
class _TranslationsAssistantMemoryCategoriesNl extends TranslationsAssistantMemoryCategoriesEn {
	_TranslationsAssistantMemoryCategoriesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get preference => 'Voorkeuren';
	@override String get dislike => 'Niet voor mij';
	@override String get household => 'Huishouden';
	@override String get habit => 'Kijkgewoonten';
	@override String get other => 'Overig';
}

// Path: assistant.memory.screen
class _TranslationsAssistantMemoryScreenNl extends TranslationsAssistantMemoryScreenEn {
	_TranslationsAssistantMemoryScreenNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Geheugen';
	@override String get tileSubtitle => 'Wat Big P over dit profiel onthoudt';
	@override late final _TranslationsAssistantMemoryScreenStatusNl status = _TranslationsAssistantMemoryScreenStatusNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenSectionsNl sections = _TranslationsAssistantMemoryScreenSectionsNl._(_root);
	@override String get deeper => 'Duik dieper';
	@override String footer({required Object n}) => 'Dit overzicht is geschreven door Big P op basis van ${n} herinneringen.';
	@override String get footerOne => 'Dit overzicht is geschreven door Big P op basis van 1 herinnering.';
	@override String footerPartial({required Object n, required Object m}) => 'Dit overzicht is geschreven door Big P op basis van ${n} van je ${m} herinneringen.';
	@override String get footerManageMenu => 'De herinneringen zelf beheer je via het menu.';
	@override String get footerManageList => 'De herinneringen zelf beheer je bij Herinneringen beheren.';
	@override String get kidsAgesLine => 'Leeftijden van kinderen staan bij Kinderprofiel.';
	@override String get fallbackNote => 'Big P kon het overzicht nu niet schrijven. Dit zijn je herinneringen.';
	@override String get ask => 'Vraag of werk bij';
	@override String get askTvHint => 'Opent het toetsenbord of dicteren';
	@override String get send => 'Versturen';
	@override String get dismissAnswer => 'Antwoord sluiten';
	@override String get needsSetup => 'Stel eerst een model in bij Instellingen, Big P.';
	@override String get askFailed => 'Big P kon nu niet antwoorden. Probeer het later opnieuw.';
	@override late final _TranslationsAssistantMemoryScreenMenuNl menu = _TranslationsAssistantMemoryScreenMenuNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenClearDialogNl clearDialog = _TranslationsAssistantMemoryScreenClearDialogNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenOffNl off = _TranslationsAssistantMemoryScreenOffNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenEmptyNl empty = _TranslationsAssistantMemoryScreenEmptyNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenKidsNl kids = _TranslationsAssistantMemoryScreenKidsNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenErrorNl error = _TranslationsAssistantMemoryScreenErrorNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenListNl list = _TranslationsAssistantMemoryScreenListNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenSourcesNl sources = _TranslationsAssistantMemoryScreenSourcesNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenSheetNl sheet = _TranslationsAssistantMemoryScreenSheetNl._(_root);
	@override late final _TranslationsAssistantMemoryScreenCodesNl codes = _TranslationsAssistantMemoryScreenCodesNl._(_root);
}

// Path: assistant.memory.sync
class _TranslationsAssistantMemorySyncNl extends TranslationsAssistantMemorySyncEn {
	_TranslationsAssistantMemorySyncNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Sync via Pleya Server';
	@override String get local => 'Opgeslagen op dit apparaat';
	@override String get syncing => 'Synchroniseren…';
	@override String get pending => 'Wijzigingen wachten op synchronisatie';
	@override String get synced => 'Wijzigingen bevestigd door de server';
	@override String get unavailable => 'Server onbereikbaar of account niet toegestaan';
	@override String get error => 'Synchronisatie mislukt. Je lokale herinneringen blijven bewaard.';
	@override String get conflict => 'Wijzigingen vragen om jouw keuze';
	@override String get quarantine => 'Het servergeheugen is gewijzigd na wissen of herstel. Controleer het voor gebruik.';
	@override String get account => 'Kies je eigen Pleya Server-account';
	@override String get noAccount => 'Er is geen geschikt Pleya Server-account gekoppeld. Meld je met je eigen account aan op een bijgewerkte server.';
	@override String preview({required Object account}) => 'Deze herinneringen delen met ${account}';
	@override String get previewNote => 'Bestaande serverherinneringen blijven bewaard. Gezinsherinneringen blijven op dit apparaat. Alleen geselecteerde herinneringen worden gedeeld.';
	@override String get connect => 'Bevestigen en synchroniseren';
	@override String get refresh => 'Nu synchroniseren';
	@override String get disconnect => 'Ontkoppelen';
	@override String get disconnectNote => 'Synchronisatie van dit profiel stoppen? Herinneringen blijven op dit apparaat en op de server.';
	@override String get reviewReset => 'Herstelde herinneringen bekijken';
	@override String get acceptReset => 'Deze serverherinneringen gebruiken';
	@override String get resetNote => 'Bevestig dit servergeheugen als nieuwe basis. Oude wachtende wijzigingen worden niet automatisch geüpload.';
	@override String get localVersion => 'Dit apparaat';
	@override String get serverVersion => 'Server';
	@override String get keepLocal => 'Deze versie bewaren';
	@override String get keepServer => 'Serverversie gebruiken';
	@override String get keepBoth => 'Beide bewaren';
	@override String get deleted => 'Verwijderd';
	@override String get select => 'Delen';
	@override String lastConfirmed({required Object time}) => 'Laatst bevestigd: ${time}';
	@override String importLimit({required Object count}) => 'Dit zou ${count} herinneringen op dit apparaat opslaan. Het maximum is 200; verwijder herinneringen voordat je koppelt.';
	@override String get clearChanged => 'De server is gewijzigd nadat je om wissen vroeg. Bekijk deze feiten en bevestig het wissen van dit servergeheugen.';
	@override String get clearServer => 'Deze serverherinneringen wissen';
	@override String get clearEverywhere => 'Alle herinneringen van dit profiel en het gekoppelde Pleya Server-account wissen? Andere gekoppelde apparaten ontvangen de wisactie zodra ze weer verbinden.';
}

// Path: assistant.jobs.scanLibrary
class _TranslationsAssistantJobsScanLibraryNl extends TranslationsAssistantJobsScanLibraryEn {
	_TranslationsAssistantJobsScanLibraryNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get running => 'Scan loopt';
	@override String get done => 'Scan klaar';
	@override String get failed => 'Scan mislukt';
	@override String get background => 'Scan loopt nog op de achtergrond';
	@override String get unknown => 'Scan: status niet meer vast te stellen';
}

// Path: assistant.jobs.retryJob
class _TranslationsAssistantJobsRetryJobNl extends TranslationsAssistantJobsRetryJobEn {
	_TranslationsAssistantJobsRetryJobNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get running => 'Taak loopt';
	@override String get done => 'Taak klaar';
	@override String get failed => 'Taak mislukt';
	@override String get background => 'Taak loopt nog op de achtergrond';
	@override String get unknown => 'Taak: status niet meer vast te stellen';
}

// Path: assistant.jobs.kinds
class _TranslationsAssistantJobsKindsNl extends TranslationsAssistantJobsKindsEn {
	_TranslationsAssistantJobsKindsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get scan_library => 'Bibliotheek scannen';
	@override String get storage_recheck_roots => 'Opslag controleren';
}

// Path: assistant.confirm.titles
class _TranslationsAssistantConfirmTitlesNl extends TranslationsAssistantConfirmTitlesEn {
	_TranslationsAssistantConfirmTitlesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get scanLibrary => 'Bibliotheek scannen';
	@override String get refreshMetadata => 'Metadata vernieuwen';
	@override String get cancelJob => 'Taak stoppen';
	@override String get retryJob => 'Taak opnieuw starten';
	@override String get createUser => 'Gebruiker aanmaken';
	@override String get setLibraryAccess => 'Toegang aanpassen';
	@override String get removeUser => 'Gebruiker verwijderen';
	@override String get createHomeRow => 'Rij op het beginscherm maken';
	@override String get createCollection => 'Collectie maken';
	@override String get requestTitle => 'Titel aanvragen';
	@override String get downloadEpisodes => 'Afleveringen downloaden';
	@override String get downloadSubtitle => 'Ondertitel downloaden';
	@override String get changePlayback => 'Afspelen aanpassen';
}

// Path: assistant.memory.screen.status
class _TranslationsAssistantMemoryScreenStatusNl extends TranslationsAssistantMemoryScreenStatusEn {
	_TranslationsAssistantMemoryScreenStatusNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get updated => 'Zojuist bijgewerkt';
	@override String updatedOn({required Object date}) => 'Bijgewerkt op ${date}';
	@override String get writing => 'Bijwerken';
	@override String get off => 'Uit';
	@override String get empty => 'Nog leeg';
	@override String get waiting => 'Wacht op je keuze';
	@override String get list => 'Lijst met herinneringen';
	@override String get kids => 'Kinderprofiel';
	@override String get error => 'Niet beschikbaar';
	@override String get asking => 'Big P denkt na';
}

// Path: assistant.memory.screen.sections
class _TranslationsAssistantMemoryScreenSectionsNl extends TranslationsAssistantMemoryScreenSectionsEn {
	_TranslationsAssistantMemoryScreenSectionsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get overview => 'Overzicht';
	@override String get preference => 'Voorkeuren';
	@override String get dislike => 'Niet voor jou';
	@override String get household => 'Huishouden';
	@override String get habit => 'Kijkgewoonten';
	@override String get other => 'Overig';
}

// Path: assistant.memory.screen.menu
class _TranslationsAssistantMemoryScreenMenuNl extends TranslationsAssistantMemoryScreenMenuEn {
	_TranslationsAssistantMemoryScreenMenuNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get open => 'Menu';
	@override String get title => 'Geheugen';
	@override String get management => 'Beheer';
	@override String get manage => 'Herinneringen beheren';
	@override String get use => 'Geheugen gebruiken';
	@override String get useOn => 'Geheugen gebruiken: Aan';
	@override String get useOff => 'Geheugen gebruiken: Uit';
	@override String get useNote => 'Big P onthoudt wat je hem vraagt te onthouden, voor dit profiel. Herinneringen blijven op dit apparaat tenzij je ze expliciet aan je eigen Pleya Server-account koppelt. Gebruik je een cloudmodel, dan gaan relevante herinneringen mee met je vraag, en voor het overzicht de herinneringen van dit profiel.';
	@override String get rewrite => 'Overzicht opnieuw schrijven';
	@override String get clear => 'Alle herinneringen wissen';
}

// Path: assistant.memory.screen.clearDialog
class _TranslationsAssistantMemoryScreenClearDialogNl extends TranslationsAssistantMemoryScreenClearDialogEn {
	_TranslationsAssistantMemoryScreenClearDialogNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Alle herinneringen wissen?';
	@override String get body => 'Big P vergeet alles wat hij over dit profiel heeft onthouden. Dit kan niet ongedaan worden gemaakt.';
	@override String get confirm => 'Wissen';
}

// Path: assistant.memory.screen.off
class _TranslationsAssistantMemoryScreenOffNl extends TranslationsAssistantMemoryScreenOffEn {
	_TranslationsAssistantMemoryScreenOffNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Geheugen staat uit.';
	@override String get body => 'Big P onthoudt niets en gebruikt niets. Bestaande herinneringen blijven bewaard tot je ze wist.';
	@override String get turnOn => 'Geheugen aanzetten';
}

// Path: assistant.memory.screen.empty
class _TranslationsAssistantMemoryScreenEmptyNl extends TranslationsAssistantMemoryScreenEmptyEn {
	_TranslationsAssistantMemoryScreenEmptyNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Nog geen herinneringen.';
	@override String get body => 'Vertel Big P wat hij over je moet weten, bijvoorbeeld: onthoud dat ik niet van horror houd.';
}

// Path: assistant.memory.screen.kids
class _TranslationsAssistantMemoryScreenKidsNl extends TranslationsAssistantMemoryScreenKidsEn {
	_TranslationsAssistantMemoryScreenKidsNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Dit is een kinderprofiel.';
	@override String get body => 'Big P gebruikt hier geen geheugen. Je kunt de herinneringen bekijken en wissen.';
}

// Path: assistant.memory.screen.error
class _TranslationsAssistantMemoryScreenErrorNl extends TranslationsAssistantMemoryScreenErrorEn {
	_TranslationsAssistantMemoryScreenErrorNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'De herinneringen zijn niet te lezen.';
	@override String get body => 'Er is niets gewijzigd. Probeer het opnieuw.';
}

// Path: assistant.memory.screen.list
class _TranslationsAssistantMemoryScreenListNl extends TranslationsAssistantMemoryScreenListEn {
	_TranslationsAssistantMemoryScreenListNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Herinneringen';
	@override String profile({required Object name}) => 'Profiel ${name}';
	@override String get search => 'Zoek in herinneringen';
	@override String get searchTv => 'Zoeken';
	@override String get searchClear => 'Zoekopdracht wissen';
	@override String get all => 'Alles';
	@override String get header => 'Herinneringen';
	@override String count({required Object n}) => '${n} herinneringen';
	@override String get countOne => '1 herinnering';
	@override String countOf({required Object n, required Object m}) => '${n} van ${m} herinneringen';
	@override String get none => 'Geen herinneringen gevonden.';
	@override String get kidsHeader => 'Uit je kinderprofiel';
	@override String get kidsAges => 'Leeftijden kinderen';
	@override String get kidsAgesNote => 'Beheerd bij Kinderprofiel';
	@override String get and => 'en';
	@override String get add => 'Herinnering toevoegen';
}

// Path: assistant.memory.screen.sources
class _TranslationsAssistantMemoryScreenSourcesNl extends TranslationsAssistantMemoryScreenSourcesEn {
	_TranslationsAssistantMemoryScreenSourcesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get userExplicit => 'Door jou gevraagd';
	@override String get assistantConfirmed => 'Voorgesteld door Big P, door jou bevestigd';
	@override String get settingsManual => 'Zelf toegevoegd';
}

// Path: assistant.memory.screen.sheet
class _TranslationsAssistantMemoryScreenSheetNl extends TranslationsAssistantMemoryScreenSheetEn {
	_TranslationsAssistantMemoryScreenSheetNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get title => 'Herinnering';
	@override String get addTitle => 'Herinnering toevoegen';
	@override String get text => 'Tekst';
	@override String get hint => 'Bijvoorbeeld: ik houd niet van horror';
	@override String get category => 'Categorie';
	@override String get source => 'Herkomst';
	@override String get created => 'Toegevoegd op';
	@override String get updated => 'Laatst gewijzigd';
	@override String get privacy => 'Sla geen wachtwoorden of medische gegevens op.';
	@override String get deleteTitle => 'Herinnering verwijderen?';
	@override String get deleteBody => 'Big P vergeet dit. Dit kan niet ongedaan worden gemaakt.';
	@override String get readOnly => 'Op een kinderprofiel kun je herinneringen bekijken en wissen, niet wijzigen.';
}

// Path: assistant.memory.screen.codes
class _TranslationsAssistantMemoryScreenCodesNl extends TranslationsAssistantMemoryScreenCodesEn {
	_TranslationsAssistantMemoryScreenCodesNl._(TranslationsNl root) : this._root = root, super.internal(root);

	final TranslationsNl _root; // ignore: unused_field

	// Translations
	@override String get exists => 'Deze herinnering staat er al.';
	@override String get duplicate => 'Een andere herinnering zegt dit al.';
	@override String get empty => 'Typ eerst een zin.';
	@override String tooLong({required Object max}) => 'Te lang. Een herinnering is één zin van hoogstens ${max} tekens.';
	@override String get notSingleLine => 'Een herinnering is één regel.';
	@override String get controlCharacters => 'Deze tekst bevat tekens die niet kunnen worden opgeslagen.';
	@override String get ownedKidsAges => 'Leeftijden van kinderen horen bij Kinderprofiel, niet in het geheugen.';
	@override String get ownedLanguage => 'Een taalvoorkeur stel je in bij Taal en ondertitels, niet in het geheugen.';
	@override String get limitReached => 'Het geheugen is vol. Verwijder eerst een herinnering.';
	@override String get notFound => 'Deze herinnering bestaat niet meer.';
	@override String get profileGone => 'Dit profiel is gewisseld of verwijderd. Er is niets gewijzigd.';
	@override String get storageFailed => 'Opslaan is niet gelukt. Er is niets gewijzigd.';
}

/// The flat map containing all translations for locale <nl>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsNl {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'states.emptyTitle' => 'Nog niets hier',
			'states.errorTitle' => 'Er ging iets mis',
			'states.offlineTitle' => 'Je bent offline',
			'states.offlineMessage' => 'Maak opnieuw verbinding om dit te laden.',
			'app.title' => 'Pleya',
			'auth.signIn' => 'Inloggen',
			'auth.signInWithPlex' => 'Inloggen met Plex',
			'auth.showQRCode' => 'Toon QR-code',
			'auth.authenticate' => 'Authenticeren',
			'auth.authenticationTimeout' => 'Inloggen is niet voltooid. Probeer het opnieuw.',
			'auth.usingJellyfinInstead' => 'Gebruik je een Jellyfin-server? Verbind met Jellyfin',
			'auth.scanQRToSignIn' => 'Scan deze QR-code om in te loggen',
			'auth.plexLinkInstructions' => ({required Object url}) => 'Of ga naar ${url} en vul deze code in:',
			'auth.preparingCode' => 'Code ophalen…',
			'auth.checkingAccount' => 'Account controleren…',
			'auth.signingIn' => 'Inloggen…',
			'auth.confirmAccountTitle' => ({required Object name}) => 'Inloggen als ${name}?',
			'auth.confirmAccountHint' => 'Ken je dit account niet? Kies dan Ander account.',
			'auth.confirmAccountContinue' => 'Doorgaan',
			'auth.otherAccount' => 'Ander account',
			'auth.accountCheckFailed' => 'Pleya kon niet nagaan welk account dit is. Je bent niet ingelogd. Probeer het opnieuw.',
			'auth.waitingForAuth' => 'Wachten op authenticatie...\nMeld je aan via je browser.',
			'auth.useBrowser' => 'Gebruik browser',
			'auth.or' => 'of',
			'auth.connectToJellyfin' => 'Verbinden met Jellyfin',
			'auth.useQuickConnect' => 'Quick Connect gebruiken',
			'auth.quickConnectInstructions' => 'Open Quick Connect in Jellyfin en voer deze code in.',
			'auth.quickConnectWaiting' => 'Wachten op goedkeuring…',
			'auth.quickConnectCancel' => 'Annuleren',
			'auth.quickConnectExpired' => 'Quick Connect is verlopen. Probeer opnieuw.',
			'auth.chooseHowToSignIn' => 'Kies hoe je inlogt',
			'auth.chooseHowToSignInDescription' => 'Pleya verbindt met je Plex- of Jellyfin-mediaserver. Kies er een om te beginnen.',
			'auth.tryAgain' => 'Opnieuw proberen',
			'auth.plexTokenLabel' => 'Plex-authenticatietoken',
			'auth.plexTokenHint' => 'Voer je plex.tv-token in',
			'auth.serviceNotReady' => 'Authenticatieservice is nog niet klaar. Probeer het zo opnieuw.',
			'auth.tagline' => 'Jouw media, op jouw manier.',
			'common.cancel' => 'Annuleren',
			'common.save' => 'Opslaan',
			'common.close' => 'Sluiten',
			'common.clear' => 'Wissen',
			'common.reset' => 'Resetten',
			'common.later' => 'Later',
			'common.submit' => 'Verzenden',
			'common.confirm' => 'Bevestigen',
			'common.retry' => 'Opnieuw proberen',
			'common.details' => 'Details',
			'common.logout' => 'Uitloggen',
			'common.unknown' => 'Onbekend',
			'common.refresh' => 'Vernieuwen',
			'common.yes' => 'Ja',
			'common.no' => 'Nee',
			'common.delete' => 'Verwijderen',
			'common.edit' => 'Bewerken',
			'common.shuffle' => 'Willekeurig',
			'common.addTo' => 'Toevoegen aan...',
			'common.createNew' => 'Nieuw aanmaken',
			'common.connect' => 'Verbinden',
			'common.disconnect' => 'Verbinding verbreken',
			'common.play' => 'Afspelen',
			'common.pause' => 'Pauzeren',
			'common.resume' => 'Hervatten',
			'common.share' => 'Delen',
			'common.error' => 'Fout',
			'common.search' => 'Zoeken',
			'common.home' => 'Home',
			'common.back' => 'Terug',
			'common.settings' => 'Opties',
			'common.mute' => 'Dempen',
			'common.ok' => 'OK',
			'common.off' => 'Uit',
			'common.on' => 'Aan',
			'common.seasonNumber' => ({required Object number}) => 'Seizoen ${number}',
			'common.episodeNumberTitle' => ({required Object number, required Object title}) => 'Aflevering ${number} - ${title}',
			'common.chapterNumber' => ({required Object number}) => 'Hoofdstuk ${number}',
			'common.reconnect' => 'Opnieuw verbinden',
			'common.exit' => 'Afsluiten',
			'common.viewAll' => 'Alles weergeven',
			'common.checkingNetwork' => 'Netwerk controleren...',
			'common.refreshingServers' => 'Servers vernieuwen...',
			'common.loadingServers' => 'Servers laden...',
			'common.connectingToServers' => 'Verbinden met servers...',
			'common.startingOfflineMode' => 'Offlinemodus starten...',
			'common.loading' => 'Laden...',
			'common.fullscreen' => 'Volledig scherm',
			'common.exitFullscreen' => 'Volledig scherm verlaten',
			'common.pressBackAgainToExit' => 'Druk nogmaals op terug om af te sluiten',
			'common.decreaseValue' => ({required Object label}) => '${label} verlagen',
			'common.increaseValue' => ({required Object label}) => '${label} verhogen',
			'common.timedOut' => 'Dit duurde te lang. Probeer het opnieuw.',
			'common.online' => 'Online',
			'common.offline' => 'Offline',
			'screens.licenses' => 'Licenties',
			'screens.switchProfile' => 'Wissel van profiel',
			'screens.whoIsWatching' => 'Wie is er aan het kijken?',
			'screens.whoIsWatchingPhone' => 'Wie kijkt er?',
			'screens.manageProfiles' => 'Profielen beheren',
			'screens.subtitleStyling' => 'Ondertitelstijl',
			'screens.mpvConfig' => 'mpv.conf',
			'screens.logs' => 'Logbestanden',
			'update.available' => 'Update beschikbaar',
			'update.versionAvailable' => ({required Object version}) => 'Versie ${version} is beschikbaar',
			'update.currentVersion' => ({required Object version}) => 'Huidig: ${version}',
			'update.skipVersion' => 'Deze versie overslaan',
			'update.viewRelease' => 'Bekijk release',
			'update.latestVersion' => 'Je hebt de nieuwste versie',
			'update.checkFailed' => 'Kon niet controleren op updates',
			'update.downloadHint' => ({required Object address}) => 'Ga in een browser naar ${address} en installeer de nieuwe versie over deze heen.',
			'update.openDownloadPage' => 'Naar de downloadpagina',
			'update.openDownloadPageFailed' => ({required Object address}) => 'De pagina ging niet open. Ga zelf in een browser naar ${address}.',
			'settings.privacy' => 'Privacy',
			'settings.showTraktDiscussions' => 'Discussies van Trakt tonen',
			'settings.shareActivity' => 'Mijn activiteit delen',
			'settings.shareActivityDescription' => 'Anderen in het huishouden zien wat jij keek',
			'settings.shareActivityServer' => ({required Object server}) => 'Mijn activiteit delen op ${server}',
			'settings.shareActivitySaveFailed' => 'Opslaan lukte niet. Er is niets gewijzigd.',
			'settings.shareActivityUnreadable' => 'Deze instelling is niet te lezen. Druk om het opnieuw te proberen.',
			'settings.searchHint' => 'Zoek in instellingen',
			'settings.urlLabel' => 'URL',
			'settings.title' => 'Instellingen',
			'settings.supportDeveloper' => 'Steun Pleya',
			'settings.supportDeveloperDescription' => 'Doneer via Liberapay om de ontwikkeling te steunen',
			'settings.language' => 'Taal',
			'settings.theme' => 'Thema',
			'settings.appearance' => 'Weergave',
			'settings.videoPlayback' => 'Afspelen',
			'settings.videoPlaybackDescription' => 'Afspeelgedrag configureren',
			'settings.advanced' => 'Geavanceerd',
			'settings.episodePosterMode' => 'Afbeelding van afleveringen',
			'settings.seriesPoster' => 'Serie poster',
			'settings.seasonPoster' => 'Seizoen poster',
			'settings.episodeThumbnail' => 'Miniatuur',
			'settings.showHeroSectionDescription' => 'Toon uitgelichte inhoud carrousel op startscherm',
			'settings.secondsLabel' => 'Seconden',
			'settings.minutesLabel' => 'Minuten',
			'settings.secondsShort' => 's',
			'settings.minutesShort' => 'm',
			'settings.durationHint' => ({required Object min, required Object max}) => 'Voer duur in (${min}-${max})',
			'settings.systemTheme' => 'Systeem',
			'settings.lightTheme' => 'Licht',
			'settings.darkTheme' => 'Donker',
			'settings.oledTheme' => 'OLED',
			'settings.libraryDensity' => 'Dichtheid',
			'settings.compact' => 'Compact',
			'settings.comfortable' => 'Comfortabel',
			'settings.viewMode' => 'Raster- of lijstweergave',
			'settings.gridView' => 'Raster',
			'settings.listView' => 'Lijst',
			'settings.showHeroSection' => 'Hero tonen',
			'settings.hoverExpandCards' => 'Kaarten uitklappen bij hover',
			'settings.hoverExpandCardsDescription' => 'Toon een voorbeeldkaart met snelknoppen als je over een poster zweeft',
			'settings.continueWatchingAction' => 'Actie voor Verder kijken',
			'settings.continueWatchingPlay' => 'Afspelen',
			'settings.continueWatchingDetails' => 'Details openen',
			'settings.episodeAction' => 'Afleveringsactie',
			'settings.episodePlay' => 'Afspelen',
			'settings.episodeDetails' => 'Details openen',
			'settings.useGlobalHubs' => 'Globale hubs gebruiken',
			'settings.useGlobalHubsDescription' => 'Toon gecombineerde home-hubs. Anders bibliotheekaanbevelingen gebruiken.',
			'settings.showServerNameOnHubs' => 'Servernaam op rijen tonen',
			'settings.showServerNameOnHubsDescription' => 'Toon servernamen altijd in hubtitels.',
			'settings.groupLibrariesByServer' => 'Bibliotheken per server groeperen',
			'settings.groupLibrariesByServerDescription' => 'Groepeer zijbalkbibliotheken onder elke mediaserver.',
			'settings.alwaysKeepSidebarOpen' => 'Zijbalk altijd open houden',
			'settings.alwaysKeepSidebarOpenDescription' => 'Zijbalk blijft uitgevouwen en inhoudsgebied past zich aan',
			'settings.showUnwatchedCount' => 'Onbekeken-aantallen tonen',
			'settings.showUnwatchedCountDescription' => 'Toon aantal ongekeken afleveringen bij series en seizoenen',
			'settings.showEpisodeNumberOnCards' => 'Afleveringsnummer op kaarten',
			'settings.showEpisodeNumberOnCardsDescription' => 'Toon seizoen- en afleveringsnummer op afleveringskaarten',
			'settings.showSeasonPostersOnTabs' => 'Seizoensposters op tabbladen',
			'settings.showSeasonPostersOnTabsDescription' => 'Toon de poster van elk seizoen boven het tabblad',
			'settings.liquidGlass' => 'Liquid Glass',
			'settings.liquidGlassDescription' => 'Glazen oppervlakken op de tabbalk, de speler en knoppen.',
			'settings.tvFullCardLayout' => 'Volledige tv-kaarten',
			'settings.tvFullCardLayoutDescription' => 'Gebruik tv-kaarten met alleen afbeeldingen en namen van acteurs als overlay',
			'settings.focusGlow' => 'Focusgloed',
			'settings.focusGlowDescription' => 'Toon een zachte gloed rond de kaart met focus',
			'settings.tvShowTitlesUnderPosters' => 'Toon titels onder posters',
			'settings.tvShowTitlesUnderPostersDescription' => 'Druk de titel af onder elke poster in de catalogus',
			'settings.tvReduceMotion' => 'Verminder beweging',
			'settings.tvReduceMotionDescription' => 'Gebruik directe overgangen in plaats van kruisvervagingen en schuifanimaties in de hele app',
			'settings.tvHeroClearLogo' => 'Toon logo op uitgelichte banner',
			'settings.tvHeroClearLogoDescription' => 'Toon het logo van een titel op de startbanner in plaats van de gedrukte titel',
			'settings.tvHeroAutoAdvance' => 'Wissel uitgelichte banner automatisch',
			'settings.tvHeroAutoAdvanceDescription' => 'Wissel na een paar seconden vanzelf tussen uitgelichte titels',
			'settings.visualEffects' => 'Visuele effecten',
			'settings.visualEffectsAuto' => 'Automatisch',
			'settings.visualEffectsAutoDescription' => 'Vermindert effecten automatisch op apparaten met beperkte prestaties',
			'settings.visualEffectsFull' => 'Volledig',
			'settings.visualEffectsReduced' => 'Verminderd',
			'settings.visualEffectsReducedDescription' => 'Minder animaties en artwork met een lagere resolutie',
			'settings.hideSpoilers' => 'Spoilers verbergen',
			'settings.hideSpoilersDescription' => 'Vervaag miniaturen en beschrijvingen voor niet-bekeken afleveringen',
			'settings.playerBackend' => 'Speler backend',
			'settings.exoPlayer' => 'ExoPlayer (Aanbevolen)',
			'settings.mpv' => 'mpv',
			'settings.hardwareDecoding' => 'Hardwaredecodering',
			'settings.hardwareDecodingDescription' => 'Gebruik hardware versnelling indien beschikbaar',
			'settings.bufferSize' => 'Bufferomvang',
			'settings.bufferSizeMB' => ({required Object size}) => '${size}MB',
			'settings.bufferSizeAuto' => 'Auto (Aanbevolen)',
			'settings.bufferSizeWarning' => ({required Object heap, required Object size}) => '${heap}MB geheugen beschikbaar. Een buffer van ${size}MB kan afspelen beïnvloeden.',
			'settings.defaultQualityTitle' => 'Standaardkwaliteit',
			'settings.defaultQualityDescription' => 'Wordt gebruikt bij het starten van de weergave. Lagere waarden verminderen de bandbreedte.',
			'settings.displayMaxResolutionTitle' => 'Maximale resolutie',
			'settings.displayMaxResolutionDescription' => 'Begrenst wat dit apparaat aan een server vraagt, ook als het bestand groter is.',
			'settings.displayMaxResolutionNow' => ({required Object resolution}) => 'gedetecteerd: ${resolution}',
			'settings.displayMaxResolutionOptions.auto' => 'Automatisch',
			'settings.displayMaxResolutionOptions.hd1080' => '1080p',
			'settings.displayMaxResolutionOptions.uhd2160' => '4K',
			'settings.displayMaxResolutionOptionDescriptions.auto' => 'Volg het scherm waar de app het kan uitlezen',
			'settings.displayMaxResolutionOptionDescriptions.hd1080' => 'Vraag nooit meer dan 1920x1080',
			'settings.displayMaxResolutionOptionDescriptions.uhd2160' => 'Vraag nooit meer dan 3840x2160',
			'settings.subtitleStyling' => 'Ondertitelstijl',
			'settings.subtitleStylingDescription' => 'Pas ondertitel uiterlijk aan',
			'settings.smallSkipDuration' => 'Kleine sprong vooruit / terug',
			'settings.largeSkipDuration' => 'Grote sprong vooruit / terug',
			'settings.rewindOnResume' => 'Terugspoelen bij hervatten',
			'settings.secondsUnit' => ({required Object seconds}) => '${seconds} seconden',
			'settings.defaultSleepTimer' => 'Standaard slaaptimer',
			'settings.minutesUnit' => ({required Object minutes}) => 'bij ${minutes} minuten',
			'settings.rememberTrackSelections' => 'Gekozen sporen onthouden',
			'settings.rememberTrackSelectionsDescription' => 'Een taal die je tijdens een serie kiest, geldt voor de volgende afleveringen. Reist via iCloud mee naar je andere Apple-toestellen.',
			'settings.writeSeriesLanguageToServer' => 'Serietaal naar server schrijven',
			'settings.writeSeriesLanguageToServerDescription' => 'Schrijft de keuze ook op de serie in Plex, zodat Android, Windows en de officiële Plex-apps hem volgen. Lukt dat niet, dan blijft je Pleya-voorkeur gewoon gelden.',
			'settings.showChapterMarkersOnTimeline' => 'Hoofdstukmarkeringen in tijdlijn',
			'settings.showChapterMarkersOnTimelineDescription' => 'Verdeel de tijdlijn bij hoofdstukgrenzen',
			'settings.clickVideoTogglesPlayback' => 'Klik op video om pauze te schakelen',
			'settings.clickVideoTogglesPlaybackDescription' => 'Klik op video om af te spelen/pauzeren in plaats van bediening te tonen.',
			'settings.videoPlayerControls' => 'Videospeler bediening',
			'settings.keyboardShortcuts' => 'Toetsenbord sneltoetsen',
			'settings.keyboardShortcutsDescription' => 'Pas toetsenbord sneltoetsen aan',
			'settings.videoPlayerNavigation' => 'Videospeler navigatie',
			'settings.videoPlayerNavigationDescription' => 'Gebruik pijltjestoetsen om door de videospeler bediening te navigeren',
			'settings.watchTogetherRelay' => 'Samen-kijken-relay',
			'settings.watchTogetherRelayDescription' => 'Stel een aangepaste relay in. Iedereen moet dezelfde server gebruiken.',
			'settings.watchTogetherRelayHint' => 'https://mijn-relay.voorbeeld.nl',
			'settings.crashReporting' => 'Crashrapportage',
			'settings.crashReportingDescription' => 'Crashrapporten verzenden om de app te verbeteren',
			'settings.debugLogging' => 'Debuglogging',
			'settings.debugLoggingDescription' => 'Schakel gedetailleerde logging in voor probleemoplossing',
			'settings.viewLogs' => 'Logboeken bekijken',
			'settings.viewLogsDescription' => 'Bekijk applicatie logs',
			'settings.clearCache' => 'Cache wissen',
			'settings.clearCacheDescription' => 'Wis gecachete afbeeldingen en gegevens. Inhoud kan langzamer laden.',
			'settings.clearCacheSuccess' => 'Cache succesvol gewist',
			'settings.resetSettings' => 'Instellingen herstellen',
			'settings.resetSettingsDescription' => 'Standaardinstellingen herstellen. Dit kan niet ongedaan worden gemaakt.',
			'settings.resetSettingsSuccess' => 'Instellingen succesvol gereset',
			'settings.backup' => 'Back-up',
			'settings.exportSettings' => 'Instellingen exporteren',
			'settings.exportSettingsDescription' => 'Sla je voorkeuren op in een bestand',
			'settings.exportSettingsSuccess' => 'Instellingen geëxporteerd',
			'settings.exportSettingsFailed' => 'Kon instellingen niet exporteren',
			'settings.importSettings' => 'Instellingen importeren',
			'settings.importSettingsDescription' => 'Voorkeuren herstellen vanuit een bestand',
			'settings.importSettingsConfirm' => 'Hiermee worden je huidige instellingen vervangen. Doorgaan?',
			'settings.importSettingsSuccess' => 'Instellingen geïmporteerd',
			'settings.importSettingsFailed' => 'Kon instellingen niet importeren',
			'settings.importSettingsInvalidFile' => 'Dit bestand is geen geldige Pleya-export',
			'settings.importSettingsNoUser' => 'Meld je aan voordat je instellingen importeert',
			'settings.icloudSync' => 'iCloud-synchronisatie',
			'settings.icloudSyncDescription' => 'Houd je voorkeuren gesynchroniseerd op al je Apple-apparaten',
			'settings.icloudSyncUnavailable' => 'Log in bij iCloud op dit apparaat om instellingen te synchroniseren',
			'settings.icloudSyncEnableFailed' => 'Kon iCloud-synchronisatie van instellingen niet inschakelen',
			'settings.icloudSyncLegacyPeer' => 'Een ander Apple-apparaat gebruikt nog een oudere Pleya-versie, waardoor instellingen er niet mee worden gedeeld. Werk Pleya overal bij om weer te synchroniseren.',
			'settings.icloudSyncStatusSyncing' => 'Synchroniseren…',
			'settings.icloudSyncStatusLastSent' => ({required Object time}) => 'Laatst verzonden naar iCloud om ${time}',
			'settings.icloudSyncStatusError' => 'Kon iCloud niet bereiken. Je instellingen zijn opgeslagen op dit apparaat.',
			'settings.icloudSyncStatusQuota' => 'iCloud heeft geen ruimte meer voor instellingen, dus niet alles wordt verzonden.',
			'settings.icloudSyncStatusOversize' => 'Sommige instellingen zijn te groot om te verzenden en blijven op dit apparaat.',
			'settings.shortcutsReset' => 'Sneltoetsen gereset naar standaard',
			'settings.about' => 'Over Pleya',
			'settings.aboutDescription' => 'App informatie en licenties',
			'settings.updates' => 'Updates',
			'settings.updateAvailable' => 'Update beschikbaar',
			'settings.checkForUpdates' => 'Controleer op updates',
			'settings.autoCheckUpdatesOnStartup' => 'Automatisch controleren op updates bij opstarten',
			'settings.autoCheckUpdatesOnStartupDescription' => 'Melden wanneer er bij start een update beschikbaar is',
			'settings.validationErrorEnterNumber' => 'Voer een geldig nummer in',
			'settings.validationErrorDuration' => ({required Object min, required Object max, required Object unit}) => 'Duur moet tussen ${min} en ${max} ${unit} zijn',
			'settings.shortcutAlreadyAssigned' => ({required Object action}) => 'Sneltoets al toegewezen aan ${action}',
			'settings.shortcutUpdated' => ({required Object action}) => 'Sneltoets bijgewerkt voor ${action}',
			'settings.autoSkip' => 'Automatisch overslaan',
			'settings.autoSkipIntro' => 'Intro automatisch overslaan',
			'settings.autoSkipIntroDescription' => 'Intro-markeringen in afleveringen na enkele seconden automatisch overslaan',
			'settings.autoSkipCredits' => 'Credits automatisch overslaan',
			'settings.autoSkipCreditsDescription' => 'Credits automatisch overslaan en volgende aflevering afspelen',
			'settings.forceSkipMarkerFallback' => 'Fallback bij ontbrekende marker',
			'settings.forceSkipMarkerFallbackDescription' => 'Gebruik hoofdstuktitelpatronen, zelfs wanneer Plex markeringen heeft',
			'settings.autoSkipDelay' => 'Vertraging voor overslaan',
			'settings.autoSkipDelayDescription' => ({required Object seconds}) => '${seconds} seconden wachten voor automatisch overslaan',
			'settings.introPattern' => 'Herkenningspatroon intro',
			'settings.introPatternDescription' => 'Reguliere expressie om intromarkeringen in hoofdstuktitels te herkennen',
			'settings.creditsPattern' => 'Herkenningspatroon credits',
			'settings.creditsPatternDescription' => 'Reguliere expressie om aftitelingmarkeringen in hoofdstuktitels te herkennen',
			'settings.invalidRegex' => 'Ongeldige reguliere expressie',
			'settings.downloads' => 'Downloads',
			'settings.downloadsDescription' => 'Opslaglocatie, alleen wifi, automatisch verwijderen',
			'settings.downloadLocationDescription' => 'Kies waar gedownloade content wordt opgeslagen',
			'settings.downloadLocationDefault' => 'Standaard (App-opslag)',
			'settings.downloadLocationCustom' => 'Aangepaste Locatie',
			'settings.selectFolder' => 'Selecteer Map',
			'settings.resetToDefault' => 'Herstel naar Standaard',
			'settings.currentPath' => ({required Object path}) => 'Huidig: ${path}',
			'settings.downloadLocationChanged' => 'Downloadlocatie gewijzigd',
			'settings.downloadLocationReset' => 'Downloadlocatie hersteld naar standaard',
			'settings.downloadLocationInvalid' => 'Geselecteerde map is niet beschrijfbaar',
			'settings.downloadLocationSelectError' => 'Kan map niet selecteren',
			'settings.downloadOnWifiOnly' => 'Alleen via wifi downloaden',
			'settings.downloadOnWifiOnlyDescription' => 'Voorkom downloads bij gebruik van mobiele data',
			'settings.autoRemoveWatchedDownloads' => 'Bekeken downloads automatisch verwijderen',
			'settings.autoRemoveWatchedDownloadsDescription' => 'Bekeken downloads automatisch verwijderen',
			'settings.cellularDownloadBlocked' => 'Downloads zijn geblokkeerd via mobiel netwerk. Gebruik WiFi of wijzig de instelling.',
			'settings.maxVolume' => 'Maximaal volume',
			'settings.maxVolumeDescription' => 'Volume boven 100% toestaan voor stille media',
			'settings.maxVolumePercent' => ({required Object percent}) => '${percent}%',
			'settings.discordRichPresence' => 'Discord Rich Presence',
			'settings.discordRichPresenceDescription' => 'Toon op Discord wat je aan het kijken bent',
			'settings.trakt' => 'Trakt',
			'settings.traktDescription' => 'Kijkgeschiedenis synchroniseren met Trakt',
			'settings.trackers' => 'Trackers',
			'settings.trackersDescription' => 'Voortgang synchroniseren met Trakt, MyAnimeList, AniList en Simkl',
			'settings.requests' => 'Aanvragen',
			'settings.requestsDescription' => 'Vraag films en series aan via Jellyseerr of Overseerr',
			'settings.libraryVisibility' => 'Zichtbaarheid per bibliotheek',
			'settings.libraryVisibilityDescription' => 'Kies welke bibliotheken in het menu verschijnen',
			'settings.companionRemoteServer' => 'Companion-afstandsbediening',
			'settings.companionRemoteServerDescription' => 'Sta mobiele apparaten op je netwerk toe om deze app te bedienen',
			'settings.pleyaFlyReceive' => 'Pleya Fly ontvangen',
			'settings.pleyaFlyReceiveDescription' => 'Een Apple TV kan het afspelen hierheen sturen. Pleya moet open staan.',
			'settings.autoPip' => 'Picture-in-Picture automatisch',
			'settings.autoPipDescription' => 'Ga naar picture-in-picture bij verlaten tijdens afspelen',
			'settings.matchContentFrameRate' => 'Inhoudsframesnelheid afstemmen',
			'settings.matchContentFrameRateDescription' => 'Stem schermverversing af op videocontent',
			'settings.matchRefreshRate' => 'Verversingssnelheid afstemmen',
			'settings.matchRefreshRateDescription' => 'Stem schermverversing af in volledig scherm',
			'settings.matchDynamicRange' => 'Dynamisch bereik afstemmen',
			'settings.matchDynamicRangeDescription' => 'Schakel HDR in voor HDR-content en daarna terug naar SDR',
			'settings.displaySwitchDelay' => 'Wachttijd voor displaywissel',
			'settings.tunneledPlayback' => 'Getunnelde weergave',
			'settings.tunneledPlaybackDescription' => 'Gebruik videotunneling. Schakel uit als HDR-afspelen zwart beeld geeft.',
			'settings.dvConversionMode' => 'Dolby Vision-conversie',
			'settings.dvConversionModeDescription' => 'Kies hoe ExoPlayer Dolby Vision Profile 7-bestanden verwerkt.',
			'settings.dvConversionAuto' => 'Auto',
			'settings.dvConversionNative' => 'Native / uitgeschakeld',
			'settings.dvConversionDv81' => 'P7 → P8.1',
			'settings.dvConversionHevcStrip' => 'P7 → HEVC',
			'settings.dvConversionAutoDescription' => 'Gebruik apparaatdetectie en normaal fallbackgedrag',
			'settings.dvConversionNativeDescription' => 'Forceer native DV7 en onderdruk DV-conversie opnieuw proberen',
			'settings.dvConversionDv81Description' => 'Forceer inline RPU-conversie naar Dolby Vision-profiel 8.1',
			'settings.dvConversionHevcStripDescription' => 'Strip Dolby Vision RPU/EL-lagen en presenteer gewone HEVC',
			'settings.requireProfileSelectionOnOpen' => 'Profielkeuze bij opstart',
			'settings.requireProfileSelectionOnOpenDescription' => 'Toon profielselectie telkens wanneer de app wordt geopend',
			'settings.forceTvMode' => 'TV-modus forceren',
			'settings.forceTvModeDescription' => 'Forceer TV-indeling. Voor apparaten zonder autodetectie. Herstart vereist.',
			'settings.startInFullscreen' => 'Starten in volledig scherm',
			'settings.startInFullscreenDescription' => 'Open Pleya bij het starten in volledig scherm',
			'settings.exitFullscreenOnPlayerClose' => 'Volledig scherm verlaten bij sluiten speler',
			'settings.exitFullscreenOnPlayerCloseDescription' => 'Verlaat automatisch volledig scherm wanneer de videospeler wordt gesloten',
			'settings.autoHidePerformanceOverlay' => 'Prestatie-overlay automatisch verbergen',
			'settings.autoHidePerformanceOverlayDescription' => 'Laat de prestatie-overlay meevervagen met de afspeelknoppen',
			'settings.showNavBarLabels' => 'Navigatielabels tonen',
			'settings.showNavBarLabelsDescription' => 'Tekstlabels onder de pictogrammen van de navigatiebalk weergeven',
			'settings.startupSection' => 'Startpagina kiezen',
			'settings.startupSectionDescription' => 'Kies welke sectie Pleya opent bij het opstarten',
			'settings.liveTvDefaultFavorites' => 'Live TV: favorieten standaard',
			'settings.liveTvDefaultFavoritesDescription' => 'Toon alleen favoriete zenders bij het openen van Live TV',
			'settings.display' => 'Scherm',
			'settings.homeScreen' => 'Home',
			'settings.navigation' => 'Navigatie',
			'settings.window' => 'Venster',
			'settings.content' => 'Inhoud',
			'settings.player' => 'Speler',
			'settings.seekAndTiming' => 'Zoeken en timing',
			'settings.audio' => 'Audio',
			'settings.audioSyncOffsetDescription' => 'Verschuif audio ten opzichte van beeld voor elke titel',
			'settings.behavior' => 'Gedrag',
			'settings.personalizedRecommendations' => 'Gepersonaliseerde aanbevelingen',
			'settings.personalizedRecommendationsDescription' => 'Leert je smaak op dit apparaat voor Aanbevolen voor jou en meer. Er verlaat niets je apparaat.',
			'settings.sectionLibrary' => 'App en afspelen',
			'settings.sectionIntegrations' => 'Koppelingen',
			'settings.homeLayout' => 'Home aanpassen',
			'settings.homeLayoutDescription' => 'Herschik of verberg de rijen op het beginscherm',
			'settings.homeLayoutEmpty' => 'Open het beginscherm één keer, dan kunnen de rijen geladen worden',
			'settings.homeLayoutMoveUp' => 'Omhoog',
			'settings.homeLayoutMoveDown' => 'Omlaag',
			'search.hint' => 'Zoek films, series, muziek...',
			'search.tryDifferentTerm' => 'Probeer een andere zoekterm',
			'search.searchYourMedia' => 'Zoek in je media',
			'search.enterTitleActorOrKeyword' => 'Voer een titel, acteur of trefwoord in',
			'search.recentSearches' => 'Recent gezocht',
			'search.clearHistory' => 'Wissen',
			'search.filters.all' => 'Alles',
			'search.filters.movies' => 'Films',
			'search.filters.shows' => 'Series',
			'search.filters.episodes' => 'Afleveringen',
			'search.filters.people' => 'Personen',
			'search.filters.other' => 'Overig',
			'search.errorTitle' => 'Zoeken mislukt',
			'search.errorNetwork' => 'Kon je servers niet bereiken. Controleer je verbinding en probeer het opnieuw.',
			'search.noServersTitle' => 'Geen servers beschikbaar',
			'search.noServersBody' => 'Voeg een server toe of verbind ermee om je media te doorzoeken.',
			'search.voiceSearch' => 'Spraakzoeken',
			'search.resultCount' => ({required Object count}) => '${count} resultaten',
			'search.oneResult' => '1 resultaat',
			'search.noResultsShort' => 'geen resultaten',
			'search.nothingOnServersTitle' => 'Niets gevonden op je servers',
			'search.nothingOnServersBody' => ({required Object count}) => 'Geen van je ${count} mediaservers heeft een titel die hierop lijkt.',
			'search.nothingOnOneServerBody' => 'Je mediaserver heeft geen titel die hierop lijkt.',
			'search.resultsIncomplete' => 'Deze resultaten zijn mogelijk niet compleet. Wat je zoekt kan er toch staan.',
			'search.searchOnRequests' => 'Zoek op Aanvragen',
			'hotkeys.setShortcutFor' => ({required Object actionName}) => 'Stel sneltoets in voor ${actionName}',
			'hotkeys.clearShortcut' => 'Wis sneltoets',
			'hotkeys.noShortcutSet' => 'Geen sneltoets ingesteld',
			'hotkeys.currentShortcut' => 'Huidige sneltoets:',
			'hotkeys.actions.playPause' => 'Afspelen/Pauzeren',
			'hotkeys.actions.volumeUp' => 'Volume omhoog',
			'hotkeys.actions.volumeDown' => 'Volume omlaag',
			'hotkeys.actions.seekForward' => ({required Object seconds}) => 'Vooruitspoelen (${seconds}s)',
			'hotkeys.actions.seekBackward' => ({required Object seconds}) => 'Terugspoelen (${seconds}s)',
			'hotkeys.actions.fullscreenToggle' => 'Volledig scherm',
			'hotkeys.actions.muteToggle' => 'Dempen',
			'hotkeys.actions.subtitleToggle' => 'Ondertiteling',
			'hotkeys.actions.audioTrackNext' => 'Volgende audiotrack',
			'hotkeys.actions.subtitleTrackNext' => 'Volgende ondertiteltrack',
			'hotkeys.actions.chapterNext' => 'Volgend hoofdstuk',
			'hotkeys.actions.chapterPrevious' => 'Vorig hoofdstuk',
			'hotkeys.actions.episodeNext' => 'Volgende aflevering',
			'hotkeys.actions.episodePrevious' => 'Vorige aflevering',
			'hotkeys.actions.speedIncrease' => 'Snelheid verhogen',
			'hotkeys.actions.speedDecrease' => 'Snelheid verlagen',
			'hotkeys.actions.speedReset' => 'Snelheid resetten',
			'hotkeys.actions.zoomIn' => 'Inzoomen',
			'hotkeys.actions.zoomOut' => 'Uitzoomen',
			'hotkeys.actions.zoomReset' => 'Zoom resetten',
			'hotkeys.actions.subSeekNext' => 'Naar volgende ondertitel',
			'hotkeys.actions.subSeekPrev' => 'Naar vorige ondertitel',
			'hotkeys.actions.shaderToggle' => 'Shaders aan/uit',
			'hotkeys.actions.skipMarker' => 'Intro/aftiteling overslaan',
			'hotkeys.actions.screenshot' => 'Schermafbeelding maken',
			'fileInfo.title' => 'Bestand info',
			'fileInfo.video' => 'Video',
			'fileInfo.audio' => 'Audio',
			'fileInfo.file' => 'Bestand',
			'fileInfo.advanced' => 'Geavanceerd',
			'fileInfo.codec' => 'Codec',
			'fileInfo.resolution' => 'Resolutie',
			'fileInfo.bitrate' => 'Bitrate',
			'fileInfo.frameRate' => 'Frame rate',
			'fileInfo.aspectRatio' => 'Beeldverhouding',
			'fileInfo.profile' => 'Profiel',
			'fileInfo.bitDepth' => 'Bit diepte',
			'fileInfo.colorSpace' => 'Kleurruimte',
			'fileInfo.colorRange' => 'Kleurbereik',
			'fileInfo.colorPrimaries' => 'Kleurprimaires',
			'fileInfo.chromaSubsampling' => 'Chroma subsampling',
			'fileInfo.channels' => 'Kanalen',
			'fileInfo.subtitles' => 'Ondertitels',
			'fileInfo.overallBitrate' => 'Totale bitrate',
			'fileInfo.path' => 'Pad',
			'fileInfo.size' => 'Grootte',
			'fileInfo.container' => 'Container',
			'fileInfo.duration' => 'Duur',
			'fileInfo.optimizedForStreaming' => 'Geoptimaliseerd voor streaming',
			'fileInfo.has64bitOffsets' => '64-bit Offsets',
			'detailActions.watchlist' => 'Kijklijst',
			'detailActions.trailer' => 'Trailer',
			'detailActions.watched' => 'Gezien',
			'detailActions.download' => 'Download',
			'detailActions.more' => 'Meer',
			'detailActions.timeLeft' => ({required Object time}) => 'nog ${time}',
			'mediaMenu.addToPlaylistOrCollection' => 'Toevoegen aan afspeellijst / collectie',
			'mediaMenu.addToPlaylist' => 'Toevoegen aan afspeellijst',
			'mediaMenu.watch' => 'Kijken',
			'mediaMenu.manage' => 'Beheren',
			'mediaMenu.moreWaysToWatch' => 'Meer manieren om te kijken',
			'mediaMenu.markAsWatched' => 'Markeer als gekeken',
			'mediaMenu.markAsUnwatched' => 'Markeer als ongekeken',
			'mediaMenu.removeFromContinueWatching' => 'Verwijderen uit Verder kijken',
			'mediaMenu.hideFromContinueWatching' => 'Verbergen uit Verder kijken',
			'mediaMenu.cwScopeThisDevice' => 'Alleen op dit apparaat',
			'mediaMenu.cwScopeAllSources' => 'Op alle bronnen',
			'mediaMenu.cwScopeMixed' => ({required Object server, required Object local}) => '${server} op de server, ${local} alleen hier',
			'mediaMenu.cwScopePartlyLocal' => 'Deels alleen op dit apparaat',
			'mediaMenu.viewDetails' => 'Details bekijken',
			'mediaMenu.goToSeries' => 'Ga naar serie',
			'mediaMenu.shufflePlay' => 'Willekeurig afspelen',
			'mediaMenu.shuffleNotAvailableOffline' => 'Shuffle is offline niet beschikbaar',
			'mediaMenu.fileInfo' => 'Bestandsinformatie',
			'mediaMenu.deleteFromServer' => 'Verwijderen van server',
			'mediaMenu.confirmDelete' => 'Deze media en bestanden van je server verwijderen?',
			'mediaMenu.deleteMultipleWarning' => 'Dit omvat alle afleveringen en hun bestanden.',
			'mediaMenu.pleyaServerDeletesFiles' => 'Pleya Server wist de bestanden van de opslag. Dat is niet terug te draaien.',
			'mediaMenu.pleyaDeletionDisabled' => 'Bestanden wissen staat uit op deze Pleya Server. Er is niets verwijderd.',
			'mediaMenu.pleyaDeletionReadOnly' => 'De opslag van deze titel is op Pleya Server alleen-lezen gekoppeld. Er is niets verwijderd.',
			'mediaMenu.pleyaDeletionRootOverlap' => 'De map van deze titel hoort ook bij een andere bibliotheek. Er is niets verwijderd.',
			'mediaMenu.pleyaDeletionScanInProgress' => 'Pleya Server scant deze bibliotheek. Er is niets verwijderd; probeer het na de scan opnieuw.',
			'mediaMenu.pleyaDeletionStorageUnavailable' => 'Pleya Server kan de opslag van deze titel nu niet bereiken. Er is niets verwijderd.',
			'mediaMenu.pleyaDeletionIncomplete' => ({required Object removed, required Object paths}) => 'Niet alles is gewist: ${removed} bestanden weg. Deze bleven staan: ${paths}',
			'mediaMenu.mediaDeletedSuccessfully' => 'Media-item succesvol verwijderd',
			'mediaMenu.mediaFailedToDelete' => 'Verwijderen van media-item mislukt',
			'mediaMenu.plexDeletionDisabled' => 'Plex weigert de verwijdering. Zet ‘Media verwijderen toestaan’ aan in de Plex-serverinstellingen en probeer opnieuw.',
			'mediaMenu.plexDeletionFilesNotRemovable' => 'Plex kon dit niet verwijderen. Controleer op de server of Plex de bestanden mag verwijderen (rechten op de map, schijf beschikbaar).',
			'mediaMenu.plexDeletionRefusedUnknown' => 'Plex weigert de verwijdering. Controleer of ‘Media verwijderen toestaan’ aan staat in de Plex-serverinstellingen en of Plex de bestanden mag verwijderen (rechten op de map, schijf beschikbaar).',
			'mediaMenu.deletionForbidden' => 'De server weigert het verwijderen: dit account mag daar geen media verwijderen. Sta verwijderen toe voor dit account in de serverinstellingen (in Jellyfin en Emby: ‘Verwijderen van media toestaan’) en probeer opnieuw.',
			'mediaMenu.plexDeletionForbidden' => 'Plex weigert het verwijderen: dit account mag op deze server geen media verwijderen. Verwijder het vanuit het account dat eigenaar is van de server.',
			'mediaMenu.deleteServerGone' => 'De server van dit item is niet verbonden. Er is niets verwijderd.',
			'mediaMenu.rate' => 'Beoordelen',
			'mediaMenu.playFromBeginning' => 'Afspelen vanaf het begin',
			'mediaMenu.playVersion' => 'Versie afspelen...',
			'rateSheet.title' => 'Beoordelen',
			_ => null,
		} ?? switch (path) {
			'rateSheet.server' => 'Server',
			'rateSheet.starValue' => ({required Object rating}) => '${rating} / 5',
			'rateSheet.scoreValue' => ({required Object score}) => '${score} / 10',
			'rateSheet.setScore' => 'Score instellen',
			'rateSheet.notRated' => 'Niet beoordeeld',
			'rateSheet.liked' => 'Geliket',
			'rateSheet.notLiked' => 'Niet geliket',
			'rateSheet.saved' => 'Opgeslagen',
			'rateSheet.notAvailable' => 'Geen match gevonden',
			'rateSheet.noConnectedTrackers' => 'Verbind een tracker in Instellingen om daar te beoordelen.',
			'accessibility.scrollCrown' => 'Door de pagina scrollen',
			'accessibility.mediaCardMovie' => ({required Object title}) => '${title}, film',
			'accessibility.mediaCardShow' => ({required Object title}) => '${title}, TV-serie',
			'accessibility.mediaCardEpisode' => ({required Object title, required Object episodeInfo}) => '${title}, ${episodeInfo}',
			'accessibility.mediaCardSeason' => ({required Object title, required Object seasonInfo}) => '${title}, ${seasonInfo}',
			'accessibility.mediaCardWatched' => 'bekeken',
			'accessibility.mediaCardPartiallyWatched' => ({required Object percent}) => '${percent} procent bekeken',
			'accessibility.mediaCardUnwatched' => 'niet bekeken',
			'accessibility.tapToPlay' => 'Tik om af te spelen',
			'tooltips.shufflePlay' => 'Willekeurig afspelen',
			'tooltips.playTrailer' => 'Trailer afspelen',
			'tooltips.markAsWatched' => 'Markeer als gekeken',
			'tooltips.markAsUnwatched' => 'Markeer als ongekeken',
			'videoControls.audioLabel' => 'Audio',
			'videoControls.subtitlesLabel' => 'Ondertitels',
			'videoControls.subtitlesPreparing' => 'Ondertitels voorbereiden',
			'videoControls.subtitlesPrepareFailed' => 'Ondertitels konden niet worden voorbereid',
			'videoControls.subtitlesPrepareRetry' => 'Opnieuw',
			'videoControls.resetToZero' => 'Reset naar 0ms',
			'videoControls.addTime' => ({required Object amount, required Object unit}) => '+${amount}${unit}',
			'videoControls.minusTime' => ({required Object amount, required Object unit}) => '-${amount}${unit}',
			'videoControls.playsLater' => ({required Object label}) => '${label} speelt later af',
			'videoControls.playsEarlier' => ({required Object label}) => '${label} speelt eerder af',
			'videoControls.noOffset' => 'Geen offset',
			'videoControls.letterbox' => 'Letterbox',
			'videoControls.fillScreen' => 'Vul scherm',
			'videoControls.stretch' => 'Uitrekken',
			'videoControls.lockRotation' => 'Vergrendel rotatie',
			'videoControls.unlockRotation' => 'Ontgrendel rotatie',
			'videoControls.timerActive' => 'Timer actief',
			'videoControls.playbackRateNormal' => 'Normaal',
			'videoControls.sleepTimerActive' => ({required Object remaining}) => 'Actief (${remaining})',
			'videoControls.playbackWillPauseIn' => ({required Object duration}) => 'Afspelen wordt gepauzeerd over ${duration}',
			'videoControls.sleepTimerEndOfVideo' => 'Einde van huidige video',
			'videoControls.sleepTimerStopAtHeader' => 'Stoppen bij',
			'videoControls.sleepTimerDurationHeader' => 'Timer',
			'videoControls.playbackWillPauseAtEnd' => 'Afspelen wordt gepauzeerd aan het einde van deze video',
			'videoControls.stillWatching' => 'Kijk je nog?',
			'videoControls.pausingIn' => ({required Object seconds}) => 'Pauze over ${seconds}s',
			'videoControls.continueWatching' => 'Doorgaan',
			'videoControls.autoPlayNext' => 'Automatisch volgende afspelen',
			'videoControls.playNext' => 'Volgende afspelen',
			'videoControls.nextEpisode' => 'Volgende aflevering',
			'videoControls.skipIntro' => 'Intro overslaan',
			'videoControls.skipCredits' => 'Aftiteling overslaan',
			'videoControls.playButton' => 'Afspelen',
			'videoControls.pauseButton' => 'Pauzeren',
			'videoControls.seekBackwardButton' => ({required Object seconds}) => 'Terugspoelen ${seconds} seconden',
			'videoControls.seekForwardButton' => ({required Object seconds}) => 'Vooruitspoelen ${seconds} seconden',
			'videoControls.previousButton' => 'Vorige aflevering',
			'videoControls.nextButton' => 'Volgende aflevering',
			'videoControls.previousChapterButton' => 'Vorig hoofdstuk',
			'videoControls.nextChapterButton' => 'Volgend hoofdstuk',
			'videoControls.muteButton' => 'Dempen',
			'videoControls.unmuteButton' => 'Dempen opheffen',
			'videoControls.settingsButton' => 'Afspeelinstellingen',
			'videoControls.tracksButton' => 'Audio en ondertitels',
			'videoControls.tracksPanel.button' => 'Audio, ondertitels en kwaliteit',
			'videoControls.tracksPanel.size' => 'Grootte',
			'videoControls.tracksPanel.sizeExtraSmall' => 'Extra klein',
			'videoControls.tracksPanel.sizeSmall' => 'Klein',
			'videoControls.tracksPanel.sizeMedium' => 'Middel',
			'videoControls.tracksPanel.sizeLarge' => 'Groot',
			'videoControls.tracksPanel.sizeExtraLarge' => 'Extra groot',
			'videoControls.tracksPanel.delay' => 'Vertraging',
			'videoControls.tracksPanel.originalOnly' => 'Deze bron speelt alleen in originele kwaliteit',
			'videoControls.tracksPanel.loading' => 'Sporen laden',
			'videoControls.chaptersButton' => 'Hoofdstukken',
			'videoControls.versionsButton' => 'Videoversies',
			'videoControls.versionQualityButton' => 'Versie en kwaliteit',
			'videoControls.versionColumnHeader' => 'Versie',
			'videoControls.qualityColumnHeader' => 'Kwaliteit',
			'videoControls.qualityOriginal' => 'Origineel',
			'videoControls.qualityPresetLabel' => ({required Object resolution, required Object bitrate}) => '${resolution}p ${bitrate} Mbps',
			'videoControls.qualityBandwidthEstimate' => ({required Object bitrate}) => '~${bitrate} Mbps',
			'videoControls.transcodeUnavailableFallback' => 'Transcoderen niet beschikbaar — originele kwaliteit wordt afgespeeld',
			'videoControls.pipButton' => 'Beeld-in-beeld modus',
			'videoControls.aspectRatioButton' => 'Beeldverhouding',
			'videoControls.ambientLighting' => 'Omgevingsverlichting',
			'videoControls.ambientIntensitySubtle' => 'Subtiel',
			'videoControls.ambientIntensityBalanced' => 'Evenwichtig',
			'videoControls.ambientIntensityBright' => 'Fel',
			'videoControls.tvPanel.information' => 'Informatie',
			'videoControls.tvPanel.audio' => 'Geluid',
			'videoControls.tvPanel.tracks' => 'Sporen',
			'videoControls.tvPanel.options' => 'Opties',
			'videoControls.tvPanel.more' => 'Meer…',
			'videoControls.tvPanel.video' => 'Video',
			'videoControls.tvPanel.display' => 'Weergave',
			'videoControls.tvPanel.playback' => 'Afspelen',
			'videoControls.tvPanel.output' => 'Uitvoer',
			'videoControls.tvPanel.styleAndTiming' => 'Stijl en timing',
			'videoControls.tvPanel.volumeBoost' => 'Volumeversterking',
			'videoControls.tvPanel.volumeBoostHint' => 'Voor stille titels; werkt op het geluid van Pleya zelf',
			'videoControls.tvPanel.volumeBoostStep' => ({required Object percent}) => '+${percent}%',
			'videoControls.tvPanel.paused' => 'Gepauzeerd',
			'videoControls.tvPanel.passthroughSetsLevel' => 'Dolby-passthrough loopt; je receiver bepaalt het niveau',
			'videoControls.tvPanel.chaptersOf' => ({required Object current, required Object total}) => '${current} van ${total}',
			'videoControls.tvPanel.textSize' => 'Tekstgrootte',
			'videoControls.tvPanel.textSizeHint' => 'Direct zichtbaar in beeld',
			'videoControls.tvPanel.textSizeExtraSmall' => 'Extra klein',
			'videoControls.tvPanel.textSizeSmall' => 'Klein',
			'videoControls.tvPanel.textSizeNormal' => 'Normaal',
			'videoControls.tvPanel.textSizeLarge' => 'Groot',
			'videoControls.tvPanel.textSizeExtraLarge' => 'Extra groot',
			'videoControls.tvPanel.background' => 'Achtergrond',
			'videoControls.tvPanel.backgroundHint' => 'Zwart vlak achter de tekst',
			'videoControls.tvPanel.allStyleSettings' => 'Alle stijlinstellingen',
			'videoControls.tvPanel.allStyleSettingsPath' => 'Mijn Pleya ▸ Instellingen ▸ Ondertitelstijl · kleur, rand, positie, vet',
			'videoControls.tvPanel.offset' => 'Verschuiving',
			'videoControls.tvPanel.syncStepHint' => 'Links en rechts 100 ms per stap · vasthouden blijft stappen',
			'videoControls.tvPanel.syncKeepsForAllTitles' => 'Blijft staan voor alle titels tot je hem terugzet',
			'videoControls.tvPanel.hint' => 'Kiezen past direct toe · Links en rechts stappen een waarde · Menu sluit het paneel',
			'videoControls.tvPanel.hintBack' => 'Menu gaat terug',
			'videoControls.tvPanel.sleepActive' => 'Slaaptimer loopt',
			'videoControls.tvPanel.sleepActiveHint' => ({required Object time, required Object remaining}) => 'Pauzeert om ${time} · nog ${remaining}',
			'videoControls.tvPanel.sleepAfter' => 'Na een tijd',
			'videoControls.tvPanel.sleepEndOfNextEpisode' => 'Einde van de volgende aflevering',
			'videoControls.tvPanel.shadersNone' => 'Geen',
			'videoControls.tvPanel.hintValueRow' => 'Links en rechts stappen de waarde · Select of Menu is klaar',
			'videoControls.fullscreenButton' => 'Volledig scherm activeren',
			'videoControls.exitFullscreenButton' => 'Volledig scherm verlaten',
			'videoControls.alwaysOnTopButton' => 'Altijd bovenop',
			'videoControls.rotationLockButton' => 'Rotatievergrendeling',
			'videoControls.lockScreen' => 'Vergrendel scherm',
			'videoControls.screenLockButton' => 'Schermvergrendeling',
			'videoControls.longPressToUnlock' => 'Lang indrukken om te ontgrendelen',
			'videoControls.timelineSlider' => 'Videotijdlijn',
			'videoControls.volumeSlider' => 'Volumeniveau',
			'videoControls.volumeHandledByDevice' => 'Volume wordt tijdens doorvoer door je audioapparaat geregeld',
			'videoControls.endsAt' => ({required Object time}) => 'Eindigt om ${time}',
			'videoControls.pipActive' => 'Afspelen in beeld-in-beeld',
			'videoControls.pipFailed' => 'Beeld-in-beeld kon niet worden gestart',
			'videoControls.screenshotSaved' => 'Schermafbeelding opgeslagen',
			'videoControls.zoomPercent' => ({required Object percent}) => 'Zoom ${percent}%',
			'videoControls.pipErrors.androidVersion' => 'Vereist Android 8.0 of nieuwer',
			'videoControls.pipErrors.iosVersion' => 'Vereist iOS 15.0 of nieuwer',
			'videoControls.pipErrors.permissionDisabled' => 'Picture-in-picture is uitgeschakeld. Schakel het in via systeeminstellingen.',
			'videoControls.pipErrors.notSupported' => 'Dit apparaat ondersteunt geen beeld-in-beeld modus',
			'videoControls.pipErrors.voSwitchFailed' => 'Kan video-uitvoer niet wisselen voor beeld-in-beeld',
			'videoControls.pipErrors.failed' => 'Beeld-in-beeld kon niet worden gestart',
			'videoControls.pipErrors.unknown' => 'Er is een fout opgetreden',
			'videoControls.chapters' => 'Hoofdstukken',
			'videoControls.noChaptersAvailable' => 'Geen hoofdstukken beschikbaar',
			'videoControls.queue' => 'Wachtrij',
			'videoControls.noQueueItems' => 'Geen items in de wachtrij',
			'videoControls.searchSubtitles' => 'Ondertitels zoeken',
			'videoControls.language' => 'Taal',
			'videoControls.noSubtitlesFound' => 'Geen ondertitels gevonden',
			'videoControls.downloadedSubtitle' => 'Gedownload',
			'videoControls.noSubtitlesAvailable' => 'Geen ondertitels beschikbaar',
			'videoControls.noAudioTracksAvailable' => 'Geen audiotracks beschikbaar',
			'videoControls.noTracksAvailable' => 'Geen tracks beschikbaar',
			'videoControls.subtitleDownloaded' => 'Ondertitel gedownload',
			'videoControls.subtitleDownloadFailed' => 'Ondertitel downloaden mislukt',
			'videoControls.searchLanguages' => 'Talen zoeken...',
			'videoControls.airplayButton' => 'AirPlay',
			'videoControls.forcedTrackSuffix' => '(Geforceerd)',
			'userStatus.admin' => 'Beheerder',
			'userStatus.restricted' => 'Beperkt',
			'userStatus.protected' => 'Beschermd',
			'userStatus.current' => 'HUIDIG',
			'messages.markedAsWatched' => 'Gemarkeerd als gekeken',
			'messages.markedAsUnwatched' => 'Gemarkeerd als ongekeken',
			'messages.markedAsWatchedOffline' => 'Gemarkeerd als gekeken (sync wanneer online)',
			'messages.markedAsUnwatchedOffline' => 'Gemarkeerd als ongekeken (sync wanneer online)',
			'messages.autoRemovedWatchedDownload' => ({required Object title}) => 'Automatisch verwijderd: ${title}',
			'messages.removedFromContinueWatching' => 'Verwijderd uit Verder kijken',
			'messages.hiddenFromContinueWatching' => 'Verborgen uit Verder kijken',
			'messages.errorLoading' => 'Fout',
			'messages.fileInfoNotAvailable' => 'Bestand informatie niet beschikbaar',
			'messages.errorLoadingFileInfo' => 'Fout bij laden bestand info',
			'messages.errorLoadingSeries' => 'Fout bij laden serie',
			'messages.musicNotSupported' => 'Muziek afspelen wordt nog niet ondersteund',
			'messages.noDescriptionAvailable' => 'Geen beschrijving beschikbaar',
			'messages.noProfilesAvailable' => 'Geen profielen beschikbaar',
			'messages.contactAdminForProfiles' => 'Neem contact op met je serverbeheerder om profielen toe te voegen',
			'messages.unableToDetermineLibrarySection' => 'Kan bibliotheeksectie voor dit item niet bepalen',
			'messages.logsCleared' => 'Logs gewist',
			'messages.logsCopied' => 'Logs gekopieerd naar klembord',
			'messages.noLogsAvailable' => 'Geen logs beschikbaar',
			'messages.libraryScanning' => ({required Object title}) => 'Scannen "${title}"...',
			'messages.libraryScanStarted' => ({required Object title}) => 'Bibliotheek scan gestart voor "${title}"',
			'messages.libraryScanFailed' => 'Kon bibliotheek niet scannen',
			'messages.metadataRefreshing' => ({required Object title}) => 'Metadata vernieuwen voor "${title}"...',
			'messages.metadataRefreshStarted' => ({required Object title}) => 'Metadata vernieuwen gestart voor "${title}"',
			'messages.metadataRefreshFailed' => 'Kon metadata niet vernieuwen',
			'messages.logoutConfirm' => 'Weet je zeker dat je wilt uitloggen?',
			'messages.noSeasonsFound' => 'Geen seizoenen gevonden',
			'messages.seasonsLoadFailed' => 'Kan seizoenen niet laden',
			'messages.noEpisodesFound' => 'Geen afleveringen gevonden in eerste seizoen',
			'messages.noEpisodesFoundGeneral' => 'Geen afleveringen gevonden',
			'messages.episodesLoadFailed' => 'Kan afleveringen niet laden',
			'messages.noResultsFound' => 'Geen resultaten gevonden',
			'messages.sleepTimerSet' => ({required Object label}) => 'Slaap timer ingesteld voor ${label}',
			'messages.noItemsAvailable' => 'Geen items beschikbaar',
			'messages.failedToCreatePlayQueueNoItems' => 'Kan afspeelwachtrij niet maken - geen items',
			'messages.failedPlayback' => ({required Object action}) => 'Afspelen van ${action} mislukt',
			'messages.switchingToCompatiblePlayer' => 'Overschakelen naar compatibele speler...',
			'messages.serverLimitTitle' => 'Afspelen mislukt',
			'messages.serverLimitBody' => 'Serverfout (HTTP 500). Waarschijnlijk weigerde een bandbreedte-/transcodeerlimiet deze sessie. Vraag de eigenaar dit aan te passen.',
			'messages.deviceLimitBody' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: 'Op deze server kan ${n} toestel tegelijk kijken met dit account, en dat aantal is nu bereikt. Stop of sluit de speler op een ander toestel en probeer het opnieuw.', other: 'Op deze server kunnen ${n} toestellen tegelijk kijken met dit account, en dat aantal is nu bereikt. Stop of sluit de speler op een ander toestel en probeer het opnieuw.', ), 
			'messages.deviceLimitBodyUnknown' => 'Op deze server kijken nu zoveel toestellen met dit account als is toegestaan. Stop of sluit de speler op een ander toestel en probeer het opnieuw.',
			'messages.streamLostBody' => 'De server geeft deze video niet langer aan dit toestel. Probeer het opnieuw om verder te kijken waar je was.',
			'messages.logsUploaded' => 'Logs geüpload',
			'messages.logsUploadFailed' => 'Uploaden van logs mislukt',
			'messages.logsUploadTooLarge' => 'Het logbestand is te groot om te uploaden. Wis het log, reproduceer het probleem en upload opnieuw.',
			'messages.logsUploadRateLimited' => ({required Object seconds}) => 'Te snel na de vorige upload. Probeer het over ${seconds} seconden opnieuw.',
			'messages.logsUploadRefused' => ({required Object status}) => 'De logserver heeft de upload geweigerd (HTTP ${status}).',
			'messages.logsUploadServerError' => ({required Object status}) => 'Er ging iets mis bij de logserver (HTTP ${status}). Probeer het later opnieuw.',
			'messages.logsUploadNetworkError' => 'Kon de logserver niet bereiken. Controleer je verbinding en probeer het opnieuw.',
			'messages.logId' => 'Log-ID',
			'messages.dvdNotSupported' => 'Dvd-schijven worden op dit apparaat niet ondersteund.',
			'messages.discNotSupported' => 'Dit schijfformaat wordt op dit apparaat niet ondersteund.',
			'subtitlingStyling.text' => 'Tekst',
			'subtitlingStyling.border' => 'Rand',
			'subtitlingStyling.background' => 'Achtergrond',
			'subtitlingStyling.fontSize' => 'Lettergrootte',
			'subtitlingStyling.textColor' => 'Tekstkleur',
			'subtitlingStyling.borderSize' => 'Rand grootte',
			'subtitlingStyling.borderColor' => 'Randkleur',
			'subtitlingStyling.backgroundOpacity' => 'Achtergrond transparantie',
			'subtitlingStyling.backgroundColor' => 'Achtergrondkleur',
			'subtitlingStyling.position' => 'Positie',
			'subtitlingStyling.assOverride' => 'ASS-overschrijving',
			'subtitlingStyling.bold' => 'Vet',
			'subtitlingStyling.italic' => 'Cursief',
			'subtitlingStyling.renderResolution' => 'Renderresolutie',
			'subtitlingStyling.renderResolutionScreen' => 'Schermresolutie',
			'subtitlingStyling.renderResolutionVideo' => 'Videoresolutie',
			'mpvConfig.title' => 'Geavanceerde MPV-configuratie',
			'mpvConfig.description' => 'Geavanceerde videospeler-instellingen',
			'mpvConfig.presets' => 'Voorinstellingen',
			'mpvConfig.noPresets' => 'Geen opgeslagen voorinstellingen',
			'mpvConfig.saveAsPreset' => 'Opslaan als voorinstelling...',
			'mpvConfig.presetName' => 'Naam voorinstelling',
			'mpvConfig.presetNameHint' => 'Voer een naam in voor deze voorinstelling',
			'mpvConfig.loadPreset' => 'Laden',
			'mpvConfig.deletePreset' => 'Verwijderen',
			'mpvConfig.presetSaved' => 'Voorinstelling opgeslagen',
			'mpvConfig.presetLoaded' => 'Voorinstelling geladen',
			'mpvConfig.presetDeleted' => 'Voorinstelling verwijderd',
			'mpvConfig.confirmDeletePreset' => 'Weet je zeker dat je deze voorinstelling wilt verwijderen?',
			'mpvConfig.configPlaceholder' => 'gpu-api=vulkan\nhwdec=auto\n# comment',
			'dialog.confirmAction' => 'Bevestig actie',
			'profiles.addPleyaProfile' => 'Pleya-profiel toevoegen',
			'profiles.switchingProfile' => 'Profiel wisselen…',
			'profiles.deleteThisProfileTitle' => 'Dit profiel verwijderen?',
			'profiles.deleteThisProfileMessage' => ({required Object displayName}) => 'Verwijder ${displayName}. Verbindingen blijven ongewijzigd.',
			'profiles.active' => 'Actief',
			'profiles.manage' => 'Beheren',
			'profiles.delete' => 'Verwijderen',
			'profiles.signOut' => 'Afmelden',
			'profiles.signOutPlexTitle' => 'Afmelden bij Plex?',
			'profiles.signOutPlexMessage' => ({required Object displayName}) => '${displayName} en alle Plex Home-gebruikers verwijderen? Je kunt altijd opnieuw inloggen. Downloads van dit account blijven op dit toestel staan en nemen ruimte in.',
			'profiles.signedOutPlex' => 'Afgemeld bij Plex.',
			'profiles.signOutFailed' => 'Afmelden mislukt.',
			'profiles.sectionTitle' => 'Profielen',
			'profiles.summarySingle' => 'Voeg profielen toe om beheerde gebruikers en lokale identiteiten te combineren',
			'profiles.summaryMultiple' => ({required Object count}) => '${count} profielen',
			'profiles.removeConnectionTitle' => 'Verbinding verwijderen?',
			'profiles.removeConnectionMessage' => ({required Object displayName, required Object connectionLabel}) => 'Verwijder ${displayName}s toegang tot ${connectionLabel}. Andere profielen behouden die.',
			'profiles.deleteProfileTitle' => 'Profiel verwijderen?',
			'profiles.deleteProfileMessage' => ({required Object displayName}) => 'Verwijder ${displayName} en de verbindingen. Servers blijven beschikbaar.',
			'profiles.profileNameLabel' => 'Profielnaam',
			'profiles.pinProtectionLabel' => 'PIN-beveiliging',
			'profiles.pinManagedByPlex' => 'PIN wordt beheerd door Plex. Bewerk op plex.tv.',
			'profiles.noPinSetEditOnPlex' => 'Geen PIN ingesteld. Bewerk de Home-gebruiker op plex.tv om er één te vereisen.',
			'profiles.setPin' => 'PIN instellen',
			'profiles.setPinTitle' => 'PIN instellen',
			'profiles.confirmPinTitle' => 'PIN bevestigen',
			'profiles.pinSet' => 'PIN ingesteld',
			'profiles.changePin' => 'Wijzigen',
			'profiles.removePin' => 'Verwijderen',
			'profiles.connectionsLabel' => 'Verbindingen',
			'profiles.add' => 'Toevoegen',
			'profiles.deleteProfileButton' => 'Profiel verwijderen',
			'profiles.noConnectionsHint' => 'Geen verbindingen — voeg er één toe om dit profiel te gebruiken.',
			'profiles.noConnections' => 'Geen verbindingen',
			'profiles.plexHomeAccount' => 'Plex Home-account',
			'profiles.connectionDefault' => 'Standaard',
			'profiles.connectionAs' => ({required Object displayName}) => 'als ${displayName}',
			'profiles.makeDefault' => 'Als standaard instellen',
			'profiles.removeConnection' => 'Verwijderen',
			'profiles.profileRenamed' => 'Profiel hernoemd.',
			'profiles.borrowAddTo' => ({required Object displayName}) => 'Toevoegen aan ${displayName}',
			'profiles.borrowExplain' => 'Leen de verbinding van een ander profiel. PIN-beveiligde profielen vereisen een PIN.',
			'profiles.borrowEmpty' => 'Nog niets te lenen.',
			'profiles.borrowEmptySubtitle' => 'Verbind Plex of Jellyfin eerst met een ander profiel.',
			'profiles.borrowFromProfile' => ({required Object displayName}) => 'Van ${displayName}',
			'profiles.borrowConnectionBorrowed' => 'Verbinding geleend.',
			'profiles.borrowFailed' => 'Kan verbinding niet lenen.',
			'profiles.incorrectPin' => 'Onjuiste PIN.',
			'profiles.plexPinNeedsInternet' => 'Deze pincode is alleen met internet te controleren. Probeer het opnieuw als je online bent.',
			'profiles.plexSignInExpiredTitle' => 'Plex-aanmelding verlopen',
			'profiles.plexSignInExpiredMessage' => ({required Object account}) => 'Plex accepteert de aanmelding van ${account} niet meer. Meld je opnieuw aan bij dat account en kies daarna je profiel.',
			'profiles.plexSignInAgainAs' => ({required Object account}) => 'Meld je aan bij ${account}.',
			'profiles.plexSignInOtherAccount' => ({required Object account}) => 'Meld je aan met het account dat hier al gekoppeld is: ${account}. Er is niets gewijzigd.',
			'profiles.tooManyPinAttempts' => ({required Object seconds}) => 'Te veel pogingen. Probeer het over ${seconds} seconden opnieuw.',
			'profiles.incorrectPinTryAgain' => 'Onjuiste PIN. Probeer het opnieuw.',
			'profiles.sourceProfileMissingParentAccount' => 'Het bronprofiel mist het bovenliggende account.',
			'profiles.failedToVerifyPin' => 'Kan PIN niet verifiëren.',
			'profiles.newProfile' => 'Nieuw profiel',
			'profiles.profileNameHint' => 'bijv. Gasten, Kinderen, Woonkamer',
			'profiles.pinProtectionOptional' => 'PIN-beveiliging (optioneel)',
			'profiles.pinExplain' => '4-cijferige PIN vereist om profielen te wisselen.',
			'profiles.continueButton' => 'Doorgaan',
			'profiles.pinsDontMatch' => 'PIN-codes komen niet overeen',
			'profiles.initializeServicesFailed' => 'Kan profielservices niet initialiseren',
			'connections.sectionTitle' => 'Verbindingen',
			'connections.addConnection' => 'Verbinding toevoegen',
			'connections.addConnectionSubtitleNoProfile' => 'Meld je aan met Plex of verbind een Jellyfin-server',
			'connections.addConnectionSubtitleScoped' => ({required Object displayName}) => 'Toevoegen aan ${displayName}: Plex, Jellyfin of een andere profielverbinding',
			'connections.sessionExpiredOne' => ({required Object name}) => 'Sessie verlopen voor ${name}',
			'connections.sessionExpiredMany' => ({required Object count}) => 'Sessie verlopen voor ${count} servers',
			'connections.signInAgain' => 'Opnieuw aanmelden',
			'connections.editJellyfinTitle' => 'Jellyfin-verbinding bewerken',
			'connections.editEmbyTitle' => 'Emby-verbinding bewerken',
			'connections.editJellyfinIntro' => ({required Object serverName}) => 'Voeg URL\'s voor ${serverName} toe of verwijder ze. Pleya gebruikt de bereikbare URL met de laagste latentie.',
			'connections.localSources' => 'Bronnen op dit apparaat',
			'connections.removeSource' => 'Bron verwijderen',
			'connections.removeSourceConfirm' => ({required Object name}) => '"${name}" verwijderen van dit apparaat? Gedownloade items blijven staan.',
			'connections.pleyaServers' => 'Pleya Servers',
			'connections.disconnectServer' => 'Verbinding verbreken',
			'connections.disconnectServerConfirm' => ({required Object name}) => 'Verbinding met "${name}" verbreken? De aanmelding voor deze server wordt van dit apparaat verwijderd. Gedownloade items blijven staan.',
			'connections.reauthRequired' => 'Opnieuw aanmelden vereist',
			'discover.discussions' => 'Discussies',
			'discover.seasonBadge' => ({required Object number}) => 'S${number}',
			'discover.commentLikes' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '${n} like', other: '${n} likes', ), 
			'discover.moreActions' => 'Meer acties',
			'discover.audioStream' => 'Audiostream',
			'discover.subtitlesRow' => 'Ondertitels',
			'discover.manageTitle' => 'Beheren',
			'discover.title' => 'Ontdekken',
			'discover.forYou' => 'Voor jou',
			'discover.switchProfile' => 'Wissel van profiel',
			'discover.noContentAvailable' => 'Geen inhoud beschikbaar',
			'discover.addMediaToLibraries' => 'Voeg wat media toe aan je bibliotheken',
			'discover.continueWatching' => 'Verder kijken',
			'discover.continueWatchingIn' => ({required Object library}) => 'Verder kijken in ${library}',
			'discover.nextUp' => 'Volgende',
			'discover.nextUpIn' => ({required Object library}) => 'Volgende in ${library}',
			'discover.recentlyAdded' => 'Recent toegevoegd',
			'discover.recentlyReleased' => 'Recent uitgebracht',
			'discover.recentlyAddedIn' => ({required Object library}) => 'Recent toegevoegd in ${library}',
			'discover.playEpisode' => ({required Object season, required Object episode}) => 'S${season}E${episode}',
			'discover.overview' => 'Overzicht',
			'discover.readMore' => 'Meer lezen',
			'discover.readMoreSemantic' => 'Volledig overzicht lezen',
			'discover.cast' => 'Acteurs',
			'discover.episodeCountWatched' => ({required Object count, required Object watched}) => '${count} afleveringen · ${watched} bekeken',
			'discover.extras' => 'Trailers & Extra\'s',
			'discover.studio' => 'Studio',
			'discover.rating' => 'Leeftijd',
			'discover.movie' => 'Film',
			'discover.watched' => 'Bekeken',
			'discover.tvShow' => 'TV Serie',
			'discover.minutesLeft' => ({required Object minutes}) => '${minutes} min over',
			'discover.nextEpisodeStatus' => 'Volgende aflevering',
			'discover.newEpisodeStatus' => 'Nieuwe aflevering',
			'discover.newSeasonStatus' => 'Nieuw seizoen',
			'discover.cwSectionResumeShows' => 'Series hervatten',
			'discover.cwSectionResumeMovies' => 'Films hervatten',
			'discover.cwSectionNextEpisodes' => 'Volgende afleveringen',
			'discover.cwSectionStale' => 'Eerder begonnen',
			'discover.hiddenItems' => 'Verborgen items',
			'discover.restoreHidden' => 'Herstellen',
			'discover.hiddenItemsHint' => 'Alleen op dit apparaat verborgen. Herstellen zet een titel terug in Verder kijken.',
			'discover.watchedAgo.today' => 'vandaag',
			'discover.watchedAgo.yesterday' => 'gisteren',
			'discover.watchedAgo.days' => ({required Object count}) => '${count} dagen geleden',
			'discover.watchedAgo.weeks' => ({required Object count}) => '${count} weken geleden',
			'discover.watchedAgo.months' => ({required Object count}) => '${count} maanden geleden',
			'discover.moreLikeThis' => 'Meer zoals dit',
			'discover.becauseYouWatched' => ({required Object title}) => 'Omdat je ${title} gekeken hebt',
			'discover.becauseYouAreWatching' => ({required Object title}) => 'Omdat je ${title} kijkt',
			'discover.latestShows' => 'Recent toegevoegde series',
			'discover.topRated' => 'Hoogst gewaardeerd',
			'discover.somethingDifferent' => 'Eens iets anders',
			'discover.topPicksForYou' => 'Aanbevolen voor jou',
			'discover.becauseYouLike' => ({required Object genre}) => 'Omdat je van ${genre} houdt',
			'discover.moreWithActor' => ({required Object name}) => 'Meer met ${name}',
			'discover.moreFromDirector' => ({required Object name}) => 'Meer van ${name}',
			'discover.hiddenGems' => 'Verborgen parels',
			'discover.watchedBy' => ({required Object names}) => 'Bekeken door ${names}',
			'discover.watchedByYou' => 'Jij',
			'discover.watchedByAnd' => 'en',
			'discover.watchedByOthers' => ({required Object count}) => '${count} anderen',
			'discover.statsPlays' => ({required Object count}) => '${count} keer afgespeeld',
			'discover.statsViewers' => ({required Object count}) => 'door ${count} mensen',
			'discover.statsWatchTime' => ({required Object duration}) => '${duration} bekeken',
			'discover.statsRecent' => ({required Object count}) => '${count} in de laatste 30 dagen',
			'discover.watchingSeriesBy' => ({required Object names}) => 'Kijken deze serie: ${names}',
			'discover.activityBy' => ({required Object names}) => 'Activiteit van ${names}',
			'discover.activityByYou' => 'jou',
			'discover.activityPlays' => ({required Object count}) => '${count}× afgespeeld',
			'discover.activityViewers' => ({required Object count}) => '${count} kijkers',
			'discover.activityOwnProgress' => ({required Object season, required Object episode}) => 'Jij bent bij S${season} A${episode}',
			'discover.techSubtitles' => 'Ondertiteling',
			'discover.techEpisode' => ({required Object season, required Object episode}) => 'Volgende aflevering · S${season} A${episode}',
			'discover.seasonsHeading' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 seizoen', other: '${n} seizoenen', ), 
			'discover.seasonEpisodes' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 aflevering', other: '${n} afleveringen', ), 
			'discover.seasonEpisodesLeft' => ({required Object count}) => '${count} nog te zien',
			'discover.trackScopeMovie' => ({required Object title}) => '${title} · geldt voor deze film',
			'discover.trackScopeSeries' => ({required Object title}) => '${title} · voor deze serie',
			'discover.trackChoiceNote' => 'Je keuze wordt onthouden en gebruikt als je op Hervatten of Afspelen drukt.',
			'discover.trackChoiceNoteOnce' => 'Wordt niet onthouden. Geldt als je vanaf deze pagina afspeelt; je profieltaal gaat voor.',
			'discover.scoreRtCritics' => 'Rotten Tomatoes, critici',
			'discover.scoreRtAudience' => 'Rotten Tomatoes, publiek',
			'discover.scoreCommunity' => 'Communityscore',
			'discover.castAndCrew' => 'Cast & Crew',
			'discover.ratingsAndReviews' => 'Ratings & Reviews',
			'discover.seriesTab' => 'Serie',
			'discover.episodeBadge' => ({required Object number}) => 'A${number}',
			'discover.directedBy' => ({required Object names}) => 'Geregisseerd door ${names}',
			'discover.trailer' => 'Trailer',
			'discover.extra' => 'Extra',
			'discover.reviews' => 'Recensies',
			'discover.reviewOpenSource' => 'Lees bij de bron',
			'mobileDetail.similarTab' => 'Vergelijkbaar',
			'mobileDetail.extrasTab' => 'Extra\'s',
			'errors.searchFailed' => 'Zoeken mislukt',
			'errors.connectionTimeout' => ({required Object context}) => 'Verbinding time-out tijdens laden ${context}',
			'errors.connectionFailed' => 'Kan geen verbinding maken met mediaserver',
			'errors.failedToLoad' => ({required Object context}) => 'Kon ${context} niet laden',
			'errors.noClientAvailable' => 'Geen client beschikbaar',
			'errors.authenticationFailed' => 'Authenticatie mislukt',
			'errors.couldNotLaunchUrl' => 'Kon auth URL niet openen',
			'errors.pleaseEnterToken' => 'Voer een token in',
			'errors.invalidToken' => 'Ongeldig token',
			'errors.failedToVerifyToken' => 'Kon token niet verifiëren',
			'errors.failedToSwitchProfile' => ({required Object displayName}) => 'Kon niet wisselen naar ${displayName}',
			'errors.failedToDeleteProfile' => ({required Object displayName}) => 'Kon ${displayName} niet verwijderen',
			'errors.failedToRate' => 'Beoordeling kon niet worden bijgewerkt',
			'errors.somethingWentWrongTryAgain' => 'Er ging iets mis. Probeer het opnieuw.',
			'errors.couldNotLoad' => ({required Object context}) => 'Kon ${context} niet laden. Probeer het opnieuw.',
			'notices.serverSilentTitle' => 'De server antwoordt nog niet',
			'notices.serverSilentWaitingTitle' => 'Wachten op de server',
			'notices.serverSilentFromStartBody' => 'De gekozen server is nog stil. Bij Nu afspelen kan Pleya een andere server gebruiken.',
			'notices.serverSilentBody' => 'Pleya weet nog niet waar je gebleven was. Bij Nu afspelen kun je een nieuwere kijkplek van een ander toestel kwijtraken.',
			'notices.serverSilentKeepWaiting' => 'Blijf wachten',
			'notices.serverSilentPlayNow' => 'Nu afspelen',
			'notices.connectionTimeoutTitle' => 'Verbinding verlopen',
			'notices.connectionTimeoutBody' => ({required Object context}) => '${context} reageerde niet op tijd',
			'notices.connectionFailedTitle' => 'Kan niet verbinden',
			'notices.connectionFailedBody' => ({required Object serverName}) => '${serverName} reageert niet',
			'notices.couldNotLoadTitle' => ({required Object context}) => 'Kon ${context} niet laden',
			'notices.genericErrorTitle' => 'Er ging iets mis',
			'notices.authFailedTitle' => 'Aanmelden mislukt',
			'notices.playbackStartingTitle' => 'Afspelen starten',
			'notices.playbackStoppedTitle' => 'Afspelen gestopt',
			'notices.playbackFileUnavailableTitle' => 'Bestand niet beschikbaar',
			'notices.playbackFileUnavailableBody' => 'De server kan niet bij het videobestand. Kijk of de schijf of map waar het op staat nog aangesloten is.',
			'notices.playbackSegmentUnavailableBody' => 'Dit deel van de video is nu niet beschikbaar',
			'notices.playbackConnectionLostBody' => 'Verbinding met de server verloren',
			'notices.playbackCodecUnsupportedBody' => 'Dit bestandsformaat wordt niet ondersteund op dit toestel',
			'notices.playbackServerErrorBody' => 'De server liep vast tijdens het transcoderen',
			'libraries.cinemaReorderHint' => 'Select: oppakken/neerzetten · ↑↓: verplaatsen · Menu: klaar',
			'libraries.cinemaVisible' => 'Zichtbaar',
			'libraries.cinemaHidden' => 'Verborgen in dit profiel',
			'libraries.cinemaOptionsHint' => 'Select voor bibliotheekopties',
			'libraries.cinemaSummaryTitle' => 'Eén bibliotheek.',
			'libraries.cinemaSummaryHint' => 'Alle mogelijkheden bij Select.',
			'libraries.alphabetScrubber' => 'Alfabetisch bladeren',
			'libraries.title' => 'Bibliotheken',
			'libraries.fallbackTitle' => 'Bibliotheek',
			'libraries.itemCount' => ({required Object count}) => '${count} items',
			'libraries.oneItem' => '1 item',
			'libraries.scanLibraryFiles' => 'Scan bibliotheek bestanden',
			'libraries.scanLibrary' => 'Scan bibliotheek',
			'libraries.analyze' => 'Analyseren',
			'libraries.analyzeLibrary' => 'Analyseer bibliotheek',
			'libraries.refreshMetadata' => 'Vernieuw metadata',
			'libraries.emptyTrash' => 'Prullenbak legen',
			'libraries.emptyingTrash' => ({required Object title}) => 'Prullenbak legen voor "${title}"...',
			'libraries.trashEmptied' => ({required Object title}) => 'Prullenbak geleegd voor "${title}"',
			'libraries.failedToEmptyTrash' => 'Kon prullenbak niet legen',
			'libraries.analyzing' => ({required Object title}) => 'Analyseren "${title}"...',
			'libraries.analysisStarted' => ({required Object title}) => 'Analyse gestart voor "${title}"',
			'libraries.failedToAnalyze' => 'Kon bibliotheek niet analyseren',
			'libraries.failedToRefreshMetadata' => 'Kon metadata niet vernieuwen',
			'libraries.failedToScan' => 'Kon bibliotheek niet scannen',
			'libraries.noLibrariesFound' => 'Geen bibliotheken gevonden',
			'libraries.allLibrariesHidden' => 'Alle bibliotheken zijn verborgen',
			'libraries.hiddenLibrariesCount' => ({required Object count}) => 'Verborgen bibliotheken (${count})',
			'libraries.thisLibraryIsEmpty' => 'Deze bibliotheek is leeg',
			'libraries.all' => 'Alles',
			'libraries.clearAll' => 'Alles wissen',
			'libraries.scanLibraryConfirm' => ({required Object title}) => 'Weet je zeker dat je "${title}" wilt scannen?',
			'libraries.nextScheduledScan' => ({required Object time}) => 'Volgende geplande scan: ${time}.',
			'libraries.analyzeLibraryConfirm' => ({required Object title}) => 'Weet je zeker dat je "${title}" wilt analyseren?',
			'libraries.refreshMetadataConfirm' => ({required Object title}) => 'Weet je zeker dat je metadata wilt vernieuwen voor "${title}"?',
			'libraries.emptyTrashConfirm' => ({required Object title}) => 'Weet je zeker dat je de prullenbak wilt legen voor "${title}"?',
			'libraries.manageLibraries' => 'Beheer bibliotheken',
			'libraries.sort' => 'Sorteren',
			'libraries.sortBy' => 'Sorteren op',
			'libraries.filterBy' => 'Filteren op',
			'libraries.filters' => 'Filters',
			'libraries.confirmActionMessage' => 'Weet je zeker dat je deze actie wilt uitvoeren?',
			'libraries.showLibrary' => 'Toon bibliotheek',
			'libraries.hideLibrary' => 'Verberg bibliotheek',
			'libraries.libraryOptions' => 'Bibliotheek opties',
			_ => null,
		} ?? switch (path) {
			'libraries.content' => 'bibliotheekinhoud',
			'libraries.selectLibrary' => 'Bibliotheek kiezen',
			'libraries.openInAllMovies' => 'Openen in Alle films',
			'libraries.openInAllSeries' => 'Openen in Alle series',
			'libraries.openInCatalogSubtitle' => 'met deze bron als filter',
			'libraries.refreshAllLibraries' => 'Alles vernieuwen',
			'libraries.reorder' => 'Ordenen',
			'libraries.reorderIntro' => 'Gebruik de pijltoetsen om de volgorde te wijzigen. Dit geldt voor de kiezer en voor Home.',
			'libraries.filtersWithCount' => ({required Object count}) => 'Filters (${count})',
			'libraries.noRecommendations' => 'Geen aanbevelingen beschikbaar',
			'libraries.noCollections' => 'Geen collecties in deze bibliotheek',
			'libraries.noFoldersFound' => 'Geen mappen gevonden',
			'libraries.folders' => 'mappen',
			'libraries.tabs.recommended' => 'Aanbevolen',
			'libraries.tabs.browse' => 'Bladeren',
			'libraries.tabs.collections' => 'Collecties',
			'libraries.tabs.playlists' => 'Afspeellijsten',
			'libraries.groupings.title' => 'Groepering',
			'libraries.groupings.all' => 'Alles',
			'libraries.groupings.movies' => 'Films',
			'libraries.groupings.shows' => 'Series',
			'libraries.groupings.seasons' => 'Seizoenen',
			'libraries.groupings.episodes' => 'Afleveringen',
			'libraries.groupings.folders' => 'Mappen',
			'libraries.filterCategories.genre' => 'Genre',
			'libraries.filterCategories.audioLanguage' => 'Audiotaal',
			'libraries.filterCategories.year' => 'Jaar',
			'libraries.filterCategories.contentRating' => 'Leeftijdsclassificatie',
			'libraries.filterCategories.tag' => 'Tag',
			'libraries.filterCategories.unwatched' => 'Onbekeken',
			'libraries.filterCategories.resolution' => 'Resolutie',
			'libraries.sortLabels.title' => 'Titel',
			'libraries.sortLabels.dateAdded' => 'Toegevoegd op',
			'libraries.sortLabels.releaseDate' => 'Uitgavedatum',
			'libraries.sortLabels.rating' => 'Beoordeling',
			'libraries.sortLabels.communityRating' => 'Communitybeoordeling',
			'libraries.sortLabels.criticRating' => 'Criticusbeoordeling',
			'libraries.sortLabels.userRating' => 'Gebruikersbeoordeling',
			'libraries.sortLabels.lastPlayed' => 'Laatst afgespeeld',
			'libraries.sortLabels.datePlayed' => 'Afspeeldatum',
			'libraries.sortLabels.playCount' => 'Aantal afspelingen',
			'libraries.sortLabels.productionYear' => 'Productiejaar',
			'libraries.sortLabels.runtime' => 'Speelduur',
			'libraries.sortLabels.officialRating' => 'Officiële beoordeling',
			'libraries.sortLabels.premiereDate' => 'Premièredatum',
			'libraries.sortLabels.startDate' => 'Begindatum',
			'libraries.sortLabels.airTime' => 'Uitzendtijd',
			'libraries.sortLabels.studio' => 'Studio',
			'libraries.sortLabels.random' => 'Willekeurig',
			'libraries.sortLabels.dateShared' => 'Gedeeld op',
			'libraries.sortLabels.latestEpisodeAirDate' => 'Laatste afleveringsuitzending',
			'libraries.sortLabels.lastEpisodeDateAdded' => 'Datum laatst toegevoegde aflevering',
			'about.title' => 'Over',
			'about.openSourceLicenses' => 'Open Source licenties',
			'about.versionLabel' => ({required Object version}) => 'Versie ${version}',
			'about.appDescription' => 'Een mooie Plex- en Jellyfin-client voor Flutter',
			'about.viewLicensesDescription' => 'Bekijk licenties van third-party bibliotheken',
			'about.sourceCode' => 'Broncode',
			'about.sourceCodeDescription' => 'Bijbehorende broncode van deze build (GPL-3.0)',
			'about.basedOnPlezy' => 'Gebaseerd op Plezy',
			'about.upstreamProject' => 'Upstream-project',
			'about.privacyPolicy' => 'Privacybeleid',
			'about.licence' => 'Licentie',
			'about.sources' => 'Bronnen',
			'about.tmdbSource' => 'TMDB: leeftijdsclassificatie, genres, cast, score, streamingdiensten, trending en vergelijkbare titels voor Big P, en beschrijvingen, genres, kijkwijzers en afbeeldingen van titels op een Pleya Server.',
			'about.tmdbAttribution' => 'This product uses the TMDB API but is not endorsed or certified by TMDB.',
			'about.wikidataSource' => 'Wikidata (CC0): leeftijdsclassificatie (MPA) van films voor Big P.',
			'about.tvmazeSource' => 'TVmaze (CC BY-SA): genres, speelduur en score van series voor Big P.',
			'about.traktSource' => 'Trakt: leeftijdsclassificatie, genres, speelduur en score voor Big P.',
			'serverSelection.allServerConnectionsFailed' => 'Kon met geen enkele server verbinden. Controleer je netwerk.',
			'serverSelection.noServersFoundForAccount' => ({required Object username, required Object email}) => 'Geen servers gevonden voor ${username} (${email})',
			'serverSelection.noServersFoundTitle' => 'Geen mediaservers gevonden',
			'serverSelection.noServersFoundDescription' => 'Je Plex-account heeft nog geen toegang tot servers. Vraag de server-eigenaar om zijn bibliotheek met je te delen, of verbind in plaats daarvan een Jellyfin-server.',
			'serverSelection.noServersFoundTryJellyfin' => 'Verbind een Jellyfin-server',
			'serverSelection.noServersFoundRetryPlex' => 'Probeer een ander Plex-account',
			'serverSelection.failedToLoadServers' => 'Kon servers niet laden',
			'serverSelection.failedToLoadServersDescription' => 'Er ging iets mis bij het laden van je servers. Controleer je internetverbinding en probeer opnieuw.',
			'serverSelection.networkErrorTitle' => 'Kan de server niet bereiken',
			'serverSelection.networkErrorDescription' => 'Pleya kon geen verbinding maken met internet. Controleer je netwerk en probeer opnieuw.',
			'hubDetail.title' => 'Titel',
			'hubDetail.releaseYear' => 'Uitgavejaar',
			'hubDetail.dateAdded' => 'Datum toegevoegd',
			'hubDetail.rating' => 'Beoordeling',
			'hubDetail.noItemsFound' => 'Geen items gevonden',
			'logs.clearLogs' => 'Wis logs',
			'logs.copyLogs' => 'Kopieer logs',
			'logs.uploadLogs' => 'Logs uploaden',
			'logs.refreshLogs' => 'Verversen',
			'logs.levelFilter' => 'Niveau',
			'logs.levelAll' => 'Alles',
			'logs.levelWarnings' => 'Waarschuwingen',
			'logs.levelErrors' => 'Fouten',
			'logs.noMatchingLogs' => 'Geen regels op dit niveau',
			'logs.lineCount' => ({required Object shown, required Object total}) => '${shown} van ${total} regels',
			'licenses.relatedPackages' => 'Gerelateerde pakketten',
			'licenses.license' => 'Licentie',
			'licenses.licenseNumber' => ({required Object number}) => 'Licentie ${number}',
			'licenses.licensesCount' => ({required Object count}) => '${count} licenties',
			'navigation.libraries' => 'Media',
			'navigation.downloads' => 'Downloads',
			'navigation.liveTv' => 'Live TV',
			'navigation.watchlist' => 'Kijklijst',
			'navigation.myPleya' => 'Mijn Pleya',
			'watchlist.title' => 'Kijklijst',
			'watchlist.seeAll' => 'Alles bekijken',
			'watchlist.empty' => 'Nog niets op je kijklijst',
			'watchlist.emptyBody' => 'Titels die je in Plex toevoegt of als Jellyfin-favoriet markeert, verschijnen hier.',
			'watchlist.emptyFiltered' => 'Geen titels binnen dit filter',
			'watchlist.retry' => 'Opnieuw proberen',
			'watchlist.notAvailable' => 'Niet beschikbaar',
			'watchlist.checking' => 'Controleren',
			'watchlist.notFoundOnServers' => 'Niet gevonden op je gekoppelde mediaservers',
			'watchlist.coverageIncomplete' => 'Een deel van je mediaservers was niet bereikbaar. Deze titel staat er misschien al.',
			'watchlist.remove' => 'Uit kijklijst verwijderen',
			'watchlist.add' => 'Aan kijklijst toevoegen',
			'watchlist.added' => 'Toegevoegd aan kijklijst',
			'watchlist.removed' => 'Verwijderd uit kijklijst',
			'watchlist.addFailed' => 'Kon je kijklijst niet bijwerken',
			'watchlist.partiallyFailed' => 'Alleen uit een deel van de lijsten verwijderd. Je kijklijst is opnieuw geladen.',
			'watchlist.offlineRejected' => 'Je hebt verbinding nodig om je kijklijst te wijzigen',
			'watchlist.filterAll' => 'Alles',
			'watchlist.filterMovies' => 'Films',
			'watchlist.filterShows' => 'Series',
			'watchlist.filterAvailable' => 'Beschikbaar',
			'watchlist.sortRecentlyAdded' => 'Recent toegevoegd',
			'watchlist.sortTitle' => 'Titel',
			'watchlist.sortYear' => 'Jaar',
			'watchlist.emptyFilteredBody' => ({required Object count}) => 'Je kijklijst heeft ${count} titels, maar geen enkele die binnen dit filter valt.',
			'watchlist.coverageIncompleteList' => 'Eén server was niet bereikbaar, dus deze lijst is mogelijk niet compleet.',
			'watchlist.rail.kind' => 'Soort',
			'watchlist.rail.availability' => 'Beschikbaarheid',
			'myPleya.title' => 'Mijn Pleya',
			'myPleya.downloadsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 download', other: '{n} downloads', ), 
			'myPleya.seeAll' => 'Bekijk alles',
			'myPleya.librariesSubtitle' => 'Films, series en eigen bronnen',
			'myPleya.downloadsSubtitle' => 'Offline beschikbaar',
			'myPleya.requestsSubtitle' => 'Je aanvragen en status',
			'myPleya.bigPSubtitle' => 'Vraag, ontdek en vind sneller.',
			'myPleya.serversOnline' => ({required Object count}) => '${count} online',
			'myPleya.activitySubtitle' => 'Wie kijkt er nu?',
			'myPleya.watchTogether' => 'Samen kijken',
			'myPleya.watchTogetherSubtitle' => 'Samen afspelen',
			'myPleya.settingsSubtitle' => 'Alles naar jouw voorkeur',
			'myPleya.aboutSubtitle' => 'Versie en informatie',
			'myPleya.logsSubtitle' => 'Diagnose en hulp',
			'myPleya.librariesCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 bibliotheek', other: '${n} bibliotheken', ), 
			'myPleya.collectionsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 collectie', other: '${n} collecties', ), 
			'myPleya.playlistsCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 lijst', other: '${n} lijsten', ), 
			'liveTv.serverNotAvailable' => 'Live TV-server is niet beschikbaar.',
			'liveTv.serverNotConnected' => 'Live TV-server is niet verbonden.',
			'liveTv.title' => 'Live TV',
			'liveTv.guide' => 'Gids',
			'liveTv.noChannels' => 'Geen zenders beschikbaar',
			'liveTv.noDvr' => 'Geen DVR geconfigureerd op een server',
			'liveTv.noPrograms' => 'Geen programmagegevens beschikbaar',
			'liveTv.liveStreamFailed' => 'Livestream mislukt',
			'liveTv.unknownProgram' => 'Onbekend programma',
			'liveTv.unknownHub' => 'Onbekend',
			'liveTv.unknownError' => 'Onbekende fout',
			'liveTv.channelNumber' => ({required Object number}) => 'Kanaal ${number}',
			'liveTv.unknownChannel' => 'Onbekend kanaal',
			'liveTv.live' => 'LIVE',
			'liveTv.reloadGuide' => 'Gids herladen',
			'liveTv.now' => 'Nu',
			'liveTv.today' => 'Vandaag',
			'liveTv.tomorrow' => 'Morgen',
			'liveTv.startsInMinutes' => ({required Object minutes}) => 'Begint over ${minutes} min',
			'liveTv.dayAtTime' => ({required Object day, required Object time}) => '${day} om ${time}',
			'liveTv.midnight' => 'Middernacht',
			'liveTv.overnight' => 'Nacht',
			'liveTv.morning' => 'Ochtend',
			'liveTv.daytime' => 'Overdag',
			'liveTv.evening' => 'Avond',
			'liveTv.lateNight' => 'Late avond',
			'liveTv.whatsOn' => 'Nu op TV',
			'liveTv.watchChannel' => 'Kanaal bekijken',
			'liveTv.favorites' => 'Favorieten',
			'liveTv.reorderFavorites' => 'Favorieten herordenen',
			'liveTv.favoritesSaveFailed' => 'Kon je favoriete kanalen niet opslaan',
			'liveTv.joinSession' => 'Deelnemen aan lopende sessie',
			'liveTv.watchFromStart' => ({required Object minutes}) => 'Kijk vanaf het begin (${minutes} min geleden)',
			'liveTv.watchLive' => 'Live kijken',
			'liveTv.goToLive' => 'Ga naar live',
			'liveTv.record' => 'Opnemen',
			'liveTv.recordEpisode' => 'Aflevering opnemen',
			'liveTv.recordSeries' => 'Serie opnemen',
			'liveTv.recordOptions' => 'Opnameopties',
			'liveTv.recordings' => 'Opnames',
			'liveTv.scheduledRecordings' => 'Gepland',
			'liveTv.recordingRules' => 'Opnameregels',
			'liveTv.noScheduledRecordings' => 'Geen geplande opnames',
			'liveTv.noRecordingRules' => 'Nog geen opnameregels',
			'liveTv.manageRecording' => 'Opname beheren',
			'liveTv.cancelRecording' => 'Opname annuleren',
			'liveTv.cancelRecordingTitle' => 'Deze opname annuleren?',
			'liveTv.cancelRecordingMessage' => ({required Object title}) => '${title} wordt niet meer opgenomen.',
			'liveTv.channelCount' => ({required Object count}) => '${count} zenders',
			'liveTv.deleteRule' => 'Regel verwijderen',
			'liveTv.oneChannel' => 'één zender',
			'liveTv.deleteRuleTitle' => 'Opnameregel verwijderen?',
			'liveTv.deleteRuleMessage' => ({required Object title}) => 'Toekomstige afleveringen van ${title} worden niet opgenomen.',
			'liveTv.recordingScheduled' => 'Opname gepland',
			'liveTv.alreadyScheduled' => 'Dit programma is al gepland',
			'liveTv.dvrAdminRequired' => 'DVR-instellingen vereisen een beheerdersaccount',
			'liveTv.recordingsReadOnly' => 'Dit is een geleende verbinding: opnames kun je bekijken, niet wijzigen.',
			'liveTv.recordingFailed' => 'Kon opname niet plannen',
			'liveTv.recordingTargetMissing' => 'Kon opnamebibliotheek niet bepalen',
			'liveTv.recordNotAvailable' => 'Opname niet beschikbaar voor dit programma',
			'liveTv.recordingCancelled' => 'Opname geannuleerd',
			'liveTv.recordingRuleDeleted' => 'Opnameregel verwijderd',
			'liveTv.processRecordingRules' => 'Regels opnieuw evalueren',
			'liveTv.loadingRecordings' => 'Opnames laden...',
			'liveTv.recordingInProgress' => 'Nu aan het opnemen',
			'liveTv.recordingsCount' => ({required Object count}) => '${count} gepland',
			'liveTv.editRule' => 'Regel bewerken',
			'liveTv.editRuleAction' => 'Bewerken',
			'liveTv.recordingRuleUpdated' => 'Opnameregel bijgewerkt',
			'liveTv.guideReloadRequested' => 'Gids-vernieuwing aangevraagd',
			'liveTv.rulesProcessRequested' => 'Regel-herevaluatie aangevraagd',
			'liveTv.recordShow' => 'Programma opnemen',
			'collections.title' => 'Collecties',
			'collections.collection' => 'Collectie',
			'collections.empty' => 'Collectie is leeg',
			'collections.emptyBody' => 'Voeg titels toe aan deze collectie om ze hier te zien.',
			'collections.inThisCollection' => 'In deze collectie',
			'collections.unknownLibrarySection' => 'Kan niet verwijderen: onbekende bibliotheeksectie',
			'collections.deleteCollection' => 'Collectie verwijderen',
			'collections.deleteConfirm' => ({required Object title}) => '"${title}" verwijderen? Dit kan niet ongedaan worden gemaakt.',
			'collections.deleted' => 'Collectie verwijderd',
			'collections.deleteFailed' => 'Collectie verwijderen mislukt',
			'collections.deleteFailedWithError' => 'Collectie verwijderen mislukt',
			'collections.failedToLoadItems' => 'Collectie-items laden mislukt',
			'collections.selectCollection' => 'Selecteer collectie',
			'collections.collectionName' => 'Collectienaam',
			'collections.enterCollectionName' => 'Voer collectienaam in',
			'collections.addedToCollection' => 'Toegevoegd aan collectie',
			'collections.errorAddingToCollection' => 'Fout bij toevoegen aan collectie',
			'collections.created' => 'Collectie gemaakt',
			'collections.removeFromCollection' => 'Verwijderen uit collectie',
			'collections.removeFromCollectionConfirm' => ({required Object title}) => '"${title}" uit deze collectie verwijderen?',
			'collections.removedFromCollection' => 'Uit collectie verwijderd',
			'collections.removeFromCollectionFailed' => 'Verwijderen uit collectie mislukt',
			'collections.removeFromCollectionError' => 'Fout bij verwijderen uit collectie',
			'collections.searchCollections' => 'Collecties zoeken...',
			'playlists.title' => 'Afspeellijsten',
			'playlists.playlist' => 'Afspeellijst',
			'playlists.noPlaylists' => 'Geen afspeellijsten gevonden',
			'playlists.create' => 'Afspeellijst maken',
			'playlists.playlistName' => 'Naam afspeellijst',
			'playlists.enterPlaylistName' => 'Voer naam afspeellijst in',
			'playlists.delete' => 'Afspeellijst verwijderen',
			'playlists.removeItem' => 'Verwijderen uit afspeellijst',
			'playlists.smartPlaylist' => 'Slimme afspeellijst',
			'playlists.itemCount' => ({required Object count}) => '${count} items',
			'playlists.oneItem' => '1 item',
			'playlists.emptyPlaylist' => 'Deze afspeellijst is leeg',
			'playlists.deleteConfirm' => 'Afspeellijst verwijderen?',
			'playlists.deleteMessage' => ({required Object name}) => 'Weet je zeker dat je "${name}" wilt verwijderen?',
			'playlists.created' => 'Afspeellijst gemaakt',
			'playlists.deleted' => 'Afspeellijst verwijderd',
			'playlists.itemAdded' => 'Toegevoegd aan afspeellijst',
			'playlists.itemRemoved' => 'Verwijderd uit afspeellijst',
			'playlists.selectPlaylist' => 'Selecteer afspeellijst',
			'playlists.errorCreating' => 'Fout bij maken afspeellijst',
			'playlists.errorDeleting' => 'Fout bij verwijderen afspeellijst',
			'playlists.errorLoading' => 'Fout bij laden afspeellijsten',
			'playlists.errorAdding' => 'Fout bij toevoegen aan afspeellijst',
			'playlists.errorReordering' => 'Fout bij herschikken van afspeellijstitem',
			'playlists.changedElsewhere' => 'Deze afspeellijst is ergens anders gewijzigd. Hij is opnieuw geladen, dus verplaats het item nog een keer.',
			'playlists.errorRemoving' => 'Fout bij verwijderen uit afspeellijst',
			'watchTogether.title' => 'Samen Kijken',
			'watchTogether.description' => 'Kijk synchroon met vrienden en familie',
			'watchTogether.createSession' => 'Sessie Maken',
			'watchTogether.creating' => 'Maken...',
			'watchTogether.joinSession' => 'Sessie Deelnemen',
			'watchTogether.joining' => 'Deelnemen...',
			'watchTogether.controlMode' => 'Controlemodus',
			'watchTogether.controlModeQuestion' => 'Wie kan het afspelen bedienen?',
			'watchTogether.hostOnly' => 'Alleen Host',
			'watchTogether.anyone' => 'Iedereen',
			'watchTogether.hostingSession' => 'Sessie Hosten',
			'watchTogether.inSession' => 'In Sessie',
			'watchTogether.sessionCode' => 'Sessiecode',
			'watchTogether.hostControlsPlayback' => 'Host bedient het afspelen',
			'watchTogether.anyoneCanControl' => 'Iedereen kan het afspelen bedienen',
			'watchTogether.hostControls' => 'Host bedient',
			'watchTogether.anyoneControls' => 'Iedereen bedient',
			'watchTogether.participants' => 'Deelnemers',
			'watchTogether.host' => 'Host',
			'watchTogether.hostBadge' => 'HOST',
			'watchTogether.youAreHost' => 'Jij bent de host',
			'watchTogether.watchingWithOthers' => 'Kijken met anderen',
			'watchTogether.endSession' => 'Sessie Beëindigen',
			'watchTogether.leaveSession' => 'Sessie Verlaten',
			'watchTogether.endSessionQuestion' => 'Sessie Beëindigen?',
			'watchTogether.leaveSessionQuestion' => 'Sessie Verlaten?',
			'watchTogether.endSessionConfirm' => 'Dit beëindigt de sessie voor alle deelnemers.',
			'watchTogether.leaveSessionConfirm' => 'Je wordt uit de sessie verwijderd.',
			'watchTogether.endSessionConfirmOverlay' => 'Dit beëindigt de kijksessie voor alle deelnemers.',
			'watchTogether.leaveSessionConfirmOverlay' => 'Je wordt losgekoppeld van de kijksessie.',
			'watchTogether.end' => 'Beëindigen',
			'watchTogether.leave' => 'Verlaten',
			'watchTogether.syncing' => 'Synchroniseren...',
			'watchTogether.joinWatchSession' => 'Kijksessie Deelnemen',
			'watchTogether.enterCodeHint' => 'Voer 5-teken code in',
			'watchTogether.pasteFromClipboard' => 'Plakken van klembord',
			'watchTogether.pleaseEnterCode' => 'Voer een sessiecode in',
			'watchTogether.codeMustBe5Chars' => 'Sessiecode moet 5 tekens zijn',
			'watchTogether.joinInstructions' => 'Voer de sessiecode van de host in om deel te nemen.',
			'watchTogether.failedToCreate' => 'Sessie maken mislukt',
			'watchTogether.failedToJoin' => 'Sessie deelnemen mislukt',
			'watchTogether.sessionCodeCopied' => 'Sessiecode gekopieerd naar klembord',
			'watchTogether.relayUnreachable' => 'Relay-server onbereikbaar. ISP-blokkering kan Watch Together verhinderen.',
			'watchTogether.reconnectingToHost' => 'Opnieuw verbinden met host...',
			'watchTogether.currentPlayback' => 'Huidige weergave',
			'watchTogether.joinCurrentPlayback' => 'Deelnemen aan huidige weergave',
			'watchTogether.joinCurrentPlaybackDescription' => 'Ga terug naar wat de host nu kijkt',
			'watchTogether.failedToOpenCurrentPlayback' => 'Huidige weergave kon niet worden geopend',
			'watchTogether.participantJoined' => ({required Object name}) => '${name} is toegetreden',
			'watchTogether.participantLeft' => ({required Object name}) => '${name} heeft de sessie verlaten',
			'watchTogether.participantPaused' => ({required Object name}) => '${name} heeft gepauzeerd',
			'watchTogether.participantResumed' => ({required Object name}) => '${name} heeft hervat',
			'watchTogether.participantSeeked' => ({required Object name}) => '${name} heeft gespoeld',
			'watchTogether.participantBuffering' => ({required Object name}) => '${name} is aan het bufferen',
			'watchTogether.participantNeedsUpdate' => ({required Object name}) => '${name} gebruikt een oudere app-versie — synchronisatie niet beschikbaar',
			'watchTogether.resumingWithout' => ({required Object name}) => 'Doorgaan zonder ${name}',
			'watchTogether.waitingForParticipants' => 'Wachten tot anderen geladen zijn...',
			'watchTogether.waitingForName' => ({required Object name}) => 'Wachten op ${name}...',
			'watchTogether.recentRooms' => 'Recente kamers',
			'watchTogether.renameRoom' => 'Kamer hernoemen',
			'watchTogether.removeRoom' => 'Verwijderen',
			'watchTogether.guestSwitchUnavailable' => 'Kon niet schakelen — server niet beschikbaar voor synchronisatie',
			'watchTogether.guestSwitchFailed' => 'Kon niet schakelen — inhoud niet gevonden op deze server',
			'watchTogether.createSessionHint' => 'Nodig anderen uit met een code',
			'watchTogether.joinSessionHint' => 'Voer de code van je gastheer in',
			'watchTogether.noRecentRooms' => 'Nog geen sessies',
			'watchTogether.noRecentRoomsHint' => 'Een sessie die je maakt of waaraan je deelneemt verschijnt hier',
			'downloads.title' => 'Downloads',
			'downloads.downloadAction' => 'Downloaden',
			'downloads.manage' => 'Beheren',
			'downloads.tvShows' => 'Series',
			'downloads.movies' => 'Films',
			'downloads.noDownloads' => 'Nog geen downloads',
			'downloads.noDownloadsDescription' => 'Gedownloade content verschijnt hier voor offline weergave',
			'downloads.downloadNow' => 'Downloaden',
			'downloads.deleteDownload' => 'Download verwijderen',
			'downloads.retryDownload' => 'Download opnieuw proberen',
			'downloads.downloadQueued' => 'Download in wachtrij',
			'downloads.waitingForNetwork' => 'Wachten op netwerk',
			'downloads.downloadResumed' => 'Download hervat',
			'downloads.serverErrorBitrate' => 'Serverfout: bestand overschrijdt mogelijk de externe bitrate-limiet',
			'downloads.storageFull' => 'Onvoldoende opslagruimte op dit apparaat',
			'downloads.episodesQueued' => ({required Object count}) => '${count} afleveringen in wachtrij voor download',
			'downloads.downloadDeleted' => 'Download verwijderd',
			'downloads.deleteConfirm' => ({required Object title}) => '"${title}" van dit apparaat verwijderen?',
			'downloads.cancelledDownloadTitle' => 'Geannuleerde download',
			'downloads.cancelledDownloadMessage' => 'Deze download is geannuleerd. Wat wil je doen?',
			'downloads.allEpisodesAlreadyDownloaded' => 'Alle afleveringen zijn al gedownload',
			'downloads.resumeDownload' => 'Download hervatten',
			'downloads.cancelledDownload' => 'Geannuleerde download',
			'downloads.syncingFile' => ({required Object file, required Object status}) => '${file} (${status} synchroniseren)',
			'downloads.downloadedFileClickToComplete' => ({required Object file}) => '${file} gedownload — klik om te voltooien',
			'downloads.partialDownloadClickToComplete' => 'Gedeeltelijk gedownload — klik om te voltooien',
			'downloads.deleting' => 'Verwijderen...',
			'downloads.deletingWithProgress' => ({required Object title, required Object current, required Object total}) => 'Verwijderen van ${title}... (${current} van ${total})',
			'downloads.queuedTooltip' => 'In wachtrij',
			'downloads.queuedFilesTooltip' => ({required Object files}) => 'In wachtrij: ${files}',
			'downloads.downloadingTooltip' => 'Downloaden...',
			'downloads.downloadingFilesTooltip' => ({required Object files}) => 'Downloaden ${files}',
			'downloads.noDownloadsTree' => 'Geen downloads',
			'downloads.pauseAll' => 'Alles pauzeren',
			'downloads.resumeAll' => 'Alles hervatten',
			'downloads.deleteAll' => 'Alles verwijderen',
			'downloads.selectVersion' => 'Versie selecteren',
			'downloads.allEpisodes' => 'Alle afleveringen',
			'downloads.unwatchedOnly' => 'Alleen onbekeken',
			'downloads.nextNUnwatched' => ({required Object count}) => 'Volgende ${count} onbekeken',
			'downloads.customAmount' => 'Aangepast aantal...',
			'downloads.includeSpecials' => 'Specials opnemen',
			'downloads.howManyEpisodes' => 'Hoeveel afleveringen?',
			'downloads.itemsQueued' => ({required Object count}) => '${count} items in downloadwachtrij',
			'downloads.keepSynced' => 'Gesynchroniseerd houden',
			'downloads.downloadOnce' => 'Eenmalig downloaden',
			'downloads.keepNUnwatched' => ({required Object count}) => '${count} onbekeken behouden',
			'downloads.editSyncRule' => 'Synchronisatieregel bewerken',
			'downloads.removeSyncRule' => 'Synchronisatieregel verwijderen',
			'downloads.removeSyncRuleConfirm' => ({required Object title}) => 'Synchronisatie van "${title}" stoppen? Gedownloade afleveringen worden behouden.',
			'downloads.syncRuleCreated' => ({required Object count}) => 'Synchronisatieregel aangemaakt — ${count} onbekeken afleveringen behouden',
			'downloads.syncRuleUpdated' => 'Synchronisatieregel bijgewerkt',
			'downloads.syncRuleRemoved' => 'Synchronisatieregel verwijderd',
			'downloads.syncedNewEpisodes' => ({required Object count, required Object title}) => '${count} nieuwe afleveringen gesynchroniseerd voor ${title}',
			'downloads.syncedNewEpisodesAcrossShows' => ({required Object count, required Object shows}) => '${count} nieuwe afleveringen gesynchroniseerd voor ${shows} series',
			'downloads.activeSyncRules' => 'Synchronisatieregels',
			'downloads.noSyncRules' => 'Geen synchronisatieregels',
			'downloads.manageSyncRule' => 'Synchronisatie beheren',
			'downloads.editEpisodeCount' => 'Aantal afleveringen',
			'downloads.editSyncFilter' => 'Synchronisatiefilter',
			'downloads.syncAllItems' => 'Alle items synchroniseren',
			'downloads.syncUnwatchedItems' => 'Ongekeken items synchroniseren',
			'downloads.syncRuleServerContext' => ({required Object server, required Object status}) => 'Server: ${server} • ${status}',
			'downloads.syncRuleAvailable' => 'Beschikbaar',
			'downloads.syncRuleOffline' => 'Offline',
			'downloads.syncRuleSignInRequired' => 'Inloggen vereist',
			'downloads.syncRuleNotAvailableForProfile' => 'Niet beschikbaar voor huidig profiel',
			'downloads.syncRuleUnknownServer' => 'Onbekende server',
			'downloads.syncRuleListCreated' => 'Synchronisatieregel aangemaakt',
			'shaders.title' => 'Shaders',
			'shaders.noShaderDescription' => 'Geen videoverbetering',
			'shaders.nvscalerDescription' => 'NVIDIA-beeldschaling voor scherpere video',
			'shaders.artcnnVariantNeutral' => 'Neutraal',
			'shaders.artcnnVariantDenoise' => 'Ruisonderdrukking',
			'shaders.artcnnVariantDenoiseSharpen' => 'Ruisonderdrukking + verscherpen',
			'shaders.qualityFast' => 'Snel',
			'shaders.qualityHQ' => 'Hoge kwaliteit',
			'shaders.mode' => 'Modus',
			'shaders.importShader' => 'Shader importeren',
			'shaders.customShaderDescription' => 'Aangepaste GLSL-shader',
			'shaders.shaderImported' => 'Shader geïmporteerd',
			'shaders.shaderImportFailed' => 'Shader importeren mislukt',
			'shaders.deleteShader' => 'Shader verwijderen',
			'shaders.deleteShaderConfirm' => ({required Object name}) => '"${name}" verwijderen?',
			'companionRemote.title' => 'Afstandsbediening',
			'companionRemote.myPleyaSubtitle' => 'Bedien een tv of computer',
			'companionRemote.connectedTo' => ({required Object name}) => 'Verbonden met ${name}',
			'companionRemote.unknownDevice' => 'Onbekend apparaat',
			'companionRemote.session.startingServer' => 'Externe server starten...',
			'companionRemote.session.failedToCreate' => 'Kan externe server niet starten:',
			'companionRemote.session.hostAddress' => 'Hostadres',
			'companionRemote.session.connected' => 'Verbonden',
			'companionRemote.session.serverRunning' => 'Externe server actief',
			'companionRemote.session.serverStopped' => 'Externe server gestopt',
			'companionRemote.session.serverRunningDescription' => 'Mobiele apparaten op je netwerk kunnen met deze app verbinden',
			'companionRemote.session.serverStoppedDescription' => 'Start de server om mobiele apparaten te laten verbinden',
			'companionRemote.session.usePhoneToControl' => 'Gebruik je mobiele apparaat om deze app te bedienen',
			'companionRemote.session.startServer' => 'Server starten',
			'companionRemote.session.stopServer' => 'Server stoppen',
			'companionRemote.session.minimize' => 'Minimaliseren',
			'companionRemote.pairing.discoveryDescription' => 'Pleya-apparaten met hetzelfde account bij Plex, Jellyfin of Pleya Server verschijnen hier',
			'companionRemote.pairing.hostAddressHint' => '192.168.1.100:48632',
			'companionRemote.pairing.connecting' => 'Verbinden...',
			'companionRemote.pairing.searchingForDevices' => 'Apparaten zoeken...',
			'companionRemote.pairing.noDevicesFound' => 'Geen apparaten gevonden op je netwerk',
			'companionRemote.pairing.noDevicesHint' => 'Open Pleya op een Apple TV of computer en gebruik dezelfde wifi',
			'companionRemote.pairing.availableDevices' => 'Beschikbare apparaten',
			'companionRemote.pairing.manualConnection' => 'Handmatige verbinding',
			'companionRemote.pairing.cryptoInitFailed' => 'Kon geen beveiligde verbinding starten. Dit profiel heeft een account bij Plex, Jellyfin of Pleya Server nodig. Een Pleya Server moet ook bereikbaar zijn.',
			'companionRemote.pairing.validationHostRequired' => 'Voer het hostadres in',
			'companionRemote.pairing.validationHostFormat' => 'Formaat moet IP:poort zijn (bijv. 192.168.1.100:48632)',
			'companionRemote.pairing.connectionTimedOut' => 'Verbinding verlopen. Gebruik hetzelfde netwerk op beide apparaten.',
			'companionRemote.pairing.sessionNotFound' => 'Apparaat niet gevonden. Zorg dat Pleya op de host draait.',
			'companionRemote.pairing.authFailed' => 'Aanmelden is niet gelukt. Gebruik op beide apparaten hetzelfde account bij Plex, Jellyfin of Pleya Server.',
			'companionRemote.pairing.failedToConnect' => 'Kan niet verbinden',
			'companionRemote.remote.disconnectConfirm' => 'Wil je de verbinding met de externe sessie verbreken?',
			'companionRemote.remote.reconnecting' => 'Opnieuw verbinden...',
			'companionRemote.remote.attemptOf' => ({required Object current}) => 'Poging ${current} van 5',
			'companionRemote.remote.retryNow' => 'Nu opnieuw proberen',
			'companionRemote.remote.tabRemote' => 'Afstandsbediening',
			'companionRemote.remote.tabPlay' => 'Afspelen',
			'companionRemote.remote.tabMore' => 'Meer',
			'companionRemote.remote.menu' => 'Menu',
			'companionRemote.remote.tabNavigation' => 'Tabnavigatie',
			'companionRemote.remote.tabDiscover' => 'Ontdekken',
			'companionRemote.remote.tabLibraries' => 'Bibliotheken',
			'companionRemote.remote.tabSearch' => 'Zoeken',
			'companionRemote.remote.tabDownloads' => 'Downloads',
			'companionRemote.remote.tabSettings' => 'Instellingen',
			'companionRemote.remote.previous' => 'Vorige',
			'companionRemote.remote.playPause' => 'Afspelen/Pauzeren',
			'companionRemote.remote.next' => 'Volgende',
			'companionRemote.remote.seekBack' => 'Terugspoelen',
			'companionRemote.remote.stop' => 'Stoppen',
			'companionRemote.remote.seekForward' => 'Vooruitspoelen',
			'companionRemote.remote.volume' => 'Volume',
			'companionRemote.remote.volumeDown' => 'Omlaag',
			'companionRemote.remote.volumeUp' => 'Omhoog',
			'companionRemote.remote.fullscreen' => 'Volledig scherm',
			'companionRemote.remote.subtitles' => 'Ondertitels',
			'companionRemote.remote.audio' => 'Audio',
			'companionRemote.remote.searchHint' => 'Zoeken op desktop...',
			'companionRemote.errors.noNetworkInterface' => 'Geen netwerkinterface gevonden',
			'companionRemote.errors.authenticationFailed' => 'Authenticatie mislukt',
			'companionRemote.errors.joinTimedOut' => 'Time-out bij deelnemen aan sessie',
			'companionRemote.errors.failedToConnectAnyAddress' => 'Kan met geen enkel adres verbinden',
			'companionRemote.errors.connectionLostAfterAttempts' => ({required Object attempts}) => 'Verbinding verloren na ${attempts} pogingen',
			'companionRemote.errors.connectionLost' => 'Verbinding verloren',
			'videoSettings.playbackSpeed' => 'Afspeelsnelheid',
			'videoSettings.zoom' => 'Zoom',
			'videoSettings.sleepTimer' => 'Slaaptimer',
			'videoSettings.audioSync' => 'Audiovertraging',
			'videoSettings.subtitleSync' => 'Ondertitelvertraging',
			'videoSettings.hdr' => 'HDR',
			'videoSettings.audioOutput' => 'Audio-uitvoer',
			'videoSettings.performanceOverlay' => 'Prestatie-overlay',
			'videoSettings.audioPassthrough' => 'Audio-doorvoer',
			'videoSettings.audioOutputTitle' => 'Audio-uitvoer',
			'videoSettings.audioOutputModes.auto' => 'Automatisch',
			'videoSettings.audioOutputModes.passthrough' => 'Doorvoeren',
			'videoSettings.audioOutputModes.pcm' => 'PCM (decoderen)',
			'videoSettings.audioOutputDecisions.passthrough' => 'Dolby-doorvoer',
			'videoSettings.audioOutputDecisions.pcmMultichannel' => 'PCM meerkanaals',
			'videoSettings.audioOutputDecisions.pcmStereo' => 'PCM stereo',
			'videoSettings.audioOutputModeDescriptions.auto' => 'Verbreedt naar meerkanaals waar de uitgang dat toelaat; stuurt nooit een bitstream',
			'videoSettings.audioOutputModeDescriptions.passthrough' => 'Stuur Dolby altijd onbewerkt naar de ontvanger',
			'videoSettings.audioOutputModeDescriptions.pcm' => 'Decodeer altijd in de app',
			'videoSettings.audioOutputRendering.monoStereo' => 'Stereo',
			'videoSettings.audioOutputRendering.surround' => 'Surround',
			'videoSettings.audioOutputRendering.spatialAudio' => 'Spatial Audio',
			'videoSettings.audioOutputRendering.dolbyAudio' => 'Dolby Audio',
			'videoSettings.audioOutputRendering.dolbyAtmos' => 'Dolby Atmos',
			'videoSettings.audioOutputNow' => ({required Object mode}) => 'nu: ${mode}',
			'videoSettings.audioNormalization' => 'Volume normaliseren',
			'videoSettings.audioNormalizationSuspended' => 'Dolby-doorvoer loopt, dus audioverwerking staat uit. Je receiver bepaalt het niveau.',
			_ => null,
		} ?? switch (path) {
			'videoSettings.audioPriorityTitle' => 'Prioriteit audiospoor',
			'videoSettings.audioPriorities.evenVolume' => 'Gelijkmatig volume',
			'videoSettings.audioPriorities.originalDolby' => 'Originele Dolby Atmos',
			'videoSettings.audioLevelVolume' => 'Audio normaliseren',
			'videoSettings.audioLevelVolumeDescription' => 'Brengt elke titel op hetzelfde niveau als de rest van je tv',
			'videoSettings.audioReduceLoudSounds' => 'Harde geluiden dempen',
			'videoSettings.audioReduceLoudSoundsDescription' => 'Verkleint het verschil tussen dialoog en harde effecten',
			'videoSettings.tryLowerQuality' => 'Probeer lagere kwaliteit',
			'videoSettings.audioPassthroughUnavailable' => 'Deze uitgang accepteert geen Dolby-bitstream — overgeschakeld op gedecodeerd geluid.',
			'performanceOverlay.color' => 'Kleur',
			'performanceOverlay.performance' => 'Prestaties',
			'performanceOverlay.buffer' => 'Buffer',
			'performanceOverlay.app' => 'App',
			'performanceOverlay.decoder' => 'Decoder',
			'performanceOverlay.rawDecoder' => 'Raw decoder',
			'performanceOverlay.tunneling' => 'Tunneling',
			'performanceOverlay.aspect' => 'Verhouding',
			'performanceOverlay.rotation' => 'Rotatie',
			'performanceOverlay.dvSource' => 'DV-bron',
			'performanceOverlay.dvPath' => 'DV-pad',
			'performanceOverlay.p7Conversion' => 'P7-conv.',
			'performanceOverlay.sampleRate' => 'Samplefrequentie',
			'performanceOverlay.audioDriver' => 'Audiostuurprogramma',
			'performanceOverlay.audioOutFormat' => 'Uitvoerformaat',
			'performanceOverlay.audioRequested' => 'Gevraagd',
			'performanceOverlay.audioActual' => 'Werkelijk',
			'performanceOverlay.audioMeasuring' => 'meten…',
			'performanceOverlay.audioBitstream' => 'bitstream',
			'performanceOverlay.audioFellBack' => 'terugval',
			'performanceOverlay.audioFilters' => 'Filters',
			'performanceOverlay.audioFiltersNone' => 'geen',
			'performanceOverlay.volume' => 'Volume',
			'performanceOverlay.pixelFormat' => 'Pixelformaat',
			'performanceOverlay.hwFormat' => 'HW-formaat',
			'performanceOverlay.matrix' => 'Matrix',
			'performanceOverlay.primaries' => 'Primaire kleuren',
			'performanceOverlay.transfer' => 'Transfer',
			'performanceOverlay.renderFps' => 'Render-FPS',
			'performanceOverlay.displayFps' => 'Scherm-FPS',
			'performanceOverlay.avSync' => 'A/V-sync',
			'performanceOverlay.dropped' => 'Gedropt',
			'performanceOverlay.dvRpus' => 'DV RPU’s',
			'performanceOverlay.dvRpuAverage' => 'DV RPU gem.',
			'performanceOverlay.dvSampleAverage' => 'DV-sample gem.',
			'performanceOverlay.maxLuma' => 'Max luma',
			'performanceOverlay.minLuma' => 'Min luma',
			'performanceOverlay.maxCll' => 'MaxCLL',
			'performanceOverlay.maxFall' => 'MaxFALL',
			'performanceOverlay.cacheUsed' => 'Cache gebruikt',
			'performanceOverlay.cacheLimit' => 'Cachelimiet',
			'performanceOverlay.speed' => 'Snelheid',
			'performanceOverlay.player' => 'Speler',
			'performanceOverlay.memory' => 'Geheugen',
			'performanceOverlay.uiFps' => 'UI FPS',
			'externalPlayer.title' => 'Externe speler',
			'externalPlayer.useExternalPlayer' => 'Externe speler gebruiken',
			'externalPlayer.useExternalPlayerDescription' => 'Open video\'s in een andere app',
			'externalPlayer.selectPlayer' => 'Speler selecteren',
			'externalPlayer.customPlayers' => 'Aangepaste spelers',
			'externalPlayer.systemDefault' => 'Systeemstandaard',
			'externalPlayer.addCustomPlayer' => 'Aangepaste speler toevoegen',
			'externalPlayer.playerName' => 'Spelernaam',
			'externalPlayer.playerNameHint' => 'Mijn speler',
			'externalPlayer.playerCommand' => 'Commando',
			'externalPlayer.playerPackage' => 'Pakketnaam',
			'externalPlayer.playerUrlScheme' => 'URL-schema',
			'externalPlayer.off' => 'Uit',
			'externalPlayer.launchFailed' => 'Kan externe speler niet openen',
			'externalPlayer.appNotInstalled' => ({required Object name}) => '${name} is niet geïnstalleerd',
			'externalPlayer.playInExternalPlayer' => 'Afspelen in externe speler',
			'metadataEdit.editMetadata' => 'Bewerken...',
			'metadataEdit.screenTitle' => 'Metadata bewerken',
			'metadataEdit.basicInfo' => 'Basisinformatie',
			'metadataEdit.artwork' => 'Artwork',
			'metadataEdit.advancedSettings' => 'Geavanceerde instellingen',
			'metadataEdit.title' => 'Titel',
			'metadataEdit.sortTitle' => 'Sorteertitel',
			'metadataEdit.originalTitle' => 'Oorspronkelijke titel',
			'metadataEdit.releaseDate' => 'Releasedatum',
			'metadataEdit.contentRating' => 'Leeftijdsclassificatie',
			'metadataEdit.studio' => 'Studio',
			'metadataEdit.tagline' => 'Tagline',
			'metadataEdit.summary' => 'Samenvatting',
			'metadataEdit.poster' => 'Poster',
			'metadataEdit.background' => 'Achtergrond',
			'metadataEdit.logo' => 'Logo',
			'metadataEdit.squareArt' => 'Vierkante afbeelding',
			'metadataEdit.selectPoster' => 'Poster selecteren',
			'metadataEdit.selectBackground' => 'Achtergrond selecteren',
			'metadataEdit.selectLogo' => 'Logo selecteren',
			'metadataEdit.selectSquareArt' => 'Vierkante afbeelding selecteren',
			'metadataEdit.fromUrl' => 'Vanaf URL',
			'metadataEdit.uploadFile' => 'Bestand uploaden',
			'metadataEdit.enterImageUrl' => 'Voer afbeeldings-URL in',
			'metadataEdit.imageUrl' => 'Afbeeldings-URL',
			'metadataEdit.metadataUpdated' => 'Metadata bijgewerkt',
			'metadataEdit.metadataUpdateFailed' => 'Metadata bijwerken mislukt',
			'metadataEdit.artworkUpdated' => 'Artwork bijgewerkt',
			'metadataEdit.artworkUpdateFailed' => 'Artwork bijwerken mislukt',
			'metadataEdit.noArtworkAvailable' => 'Geen artwork beschikbaar',
			'metadataEdit.notSet' => 'Niet ingesteld',
			'metadataEdit.libraryDefault' => 'Bibliotheekstandaard',
			'metadataEdit.accountDefault' => 'Accountstandaard',
			'metadataEdit.seriesDefault' => 'Seriestandaard',
			'metadataEdit.episodeSorting' => 'Afleveringen sorteren',
			'metadataEdit.oldestFirst' => 'Oudste eerst',
			'metadataEdit.newestFirst' => 'Nieuwste eerst',
			'metadataEdit.keep' => 'Bewaren',
			'metadataEdit.allEpisodes' => 'Alle afleveringen',
			'metadataEdit.latestEpisodes' => ({required Object count}) => '${count} nieuwste afleveringen',
			'metadataEdit.latestEpisode' => 'Nieuwste aflevering',
			'metadataEdit.episodesAddedPastDays' => ({required Object count}) => 'Afleveringen toegevoegd in de afgelopen ${count} dagen',
			'metadataEdit.deleteAfterPlaying' => 'Afleveringen verwijderen na afspelen',
			'metadataEdit.never' => 'Nooit',
			'metadataEdit.afterADay' => 'Na een dag',
			'metadataEdit.afterAWeek' => 'Na een week',
			'metadataEdit.afterAMonth' => 'Na een maand',
			'metadataEdit.onNextRefresh' => 'Bij volgende verversing',
			'metadataEdit.seasons' => 'Seizoenen',
			'metadataEdit.show' => 'Tonen',
			'metadataEdit.hide' => 'Verbergen',
			'metadataEdit.episodeOrdering' => 'Afleveringsvolgorde',
			'metadataEdit.tmdbAiring' => 'The Movie Database (Uitgezonden)',
			'metadataEdit.tvdbAiring' => 'TheTVDB (Uitgezonden)',
			'metadataEdit.tvdbAbsolute' => 'TheTVDB (Absoluut)',
			'metadataEdit.metadataLanguage' => 'Metadatataal',
			'metadataEdit.useOriginalTitle' => 'Oorspronkelijke titel gebruiken',
			'metadataEdit.preferredAudioLanguage' => 'Voorkeurstaal audio',
			'metadataEdit.preferredSubtitleLanguage' => 'Voorkeurstaal ondertiteling',
			'metadataEdit.subtitleMode' => 'Automatische ondertitelselectie',
			'metadataEdit.manuallySelected' => 'Handmatig geselecteerd',
			'metadataEdit.shownWithForeignAudio' => 'Weergeven bij anderstalig geluid',
			'metadataEdit.alwaysEnabled' => 'Altijd ingeschakeld',
			'metadataEdit.tags' => 'Tags',
			'metadataEdit.addTag' => 'Tag toevoegen',
			'metadataEdit.genre' => 'Genre',
			'metadataEdit.director' => 'Regisseur',
			'metadataEdit.writer' => 'Schrijver',
			'metadataEdit.producer' => 'Producent',
			'metadataEdit.country' => 'Land',
			'metadataEdit.collection' => 'Collectie',
			'metadataEdit.label' => 'Label',
			'metadataEdit.style' => 'Stijl',
			'metadataEdit.mood' => 'Stemming',
			'matchScreen.match' => 'Koppelen...',
			'matchScreen.fixMatch' => 'Koppeling herstellen...',
			'matchScreen.unmatch' => 'Ontkoppelen',
			'matchScreen.unmatchConfirm' => 'Deze match wissen? Plex behandelt dit als niet-gematcht tot het opnieuw gematcht is.',
			'matchScreen.unmatchSuccess' => 'Item ontkoppeld',
			'matchScreen.unmatchFailed' => 'Kon item niet ontkoppelen',
			'matchScreen.matchApplied' => 'Koppeling toegepast',
			'matchScreen.matchFailed' => 'Koppeling kon niet worden toegepast',
			'matchScreen.titleHint' => 'Titel',
			'matchScreen.yearHint' => 'Jaar',
			'matchScreen.search' => 'Zoeken',
			'matchScreen.noMatchesFound' => 'Geen overeenkomsten gevonden',
			'serverTasks.title' => 'Servertaken',
			'serverTasks.failedToLoad' => 'Taken konden niet worden geladen',
			'serverTasks.noTasks' => 'Geen actieve taken',
			'trakt.title' => 'Trakt',
			'trakt.connected' => 'Verbonden',
			'trakt.connectedAs' => ({required Object username}) => 'Verbonden als @${username}',
			'trakt.disconnectConfirm' => 'Trakt-account loskoppelen?',
			'trakt.disconnectConfirmBody' => 'Pleya stopt met gebeurtenissen naar Trakt sturen. Je kunt altijd opnieuw verbinden.',
			'trakt.disconnectUnconfirmed' => 'Losgekoppeld in Pleya, maar Trakt heeft dat niet bevestigd. Verwijder Pleya zo nodig in je Trakt-instellingen.',
			'trakt.scrobble' => 'Realtime scrobbling',
			'trakt.scrobbleDescription' => 'Verstuur play-, pauze- en stopgebeurtenissen tijdens afspelen naar Trakt.',
			'trakt.watchedSync' => 'Bekeken-status synchroniseren',
			'trakt.watchedSyncDescription' => 'Wanneer je items als bekeken markeert in Pleya, worden ze ook op Trakt gemarkeerd.',
			'trakt.sendTitle' => 'Je kijkgedrag naar Trakt sturen?',
			'trakt.sendBody' => 'Pleya stuurt afspeelgebeurtenissen en bekeken-markeringen alleen naar Trakt als je dat toestaat. Je kunt dit later wijzigen onder Trakt in Instellingen.',
			'trakt.sendAllow' => 'Toestaan',
			'trakt.sendDecline' => 'Nu niet',
			'trackers.title' => 'Trackers',
			'trackers.hubSubtitle' => 'Synchroniseer kijkvoortgang met Trakt en andere diensten.',
			'trackers.notConnected' => 'Niet verbonden',
			'trackers.connectedAs' => ({required Object username}) => 'Verbonden als @${username}',
			'trackers.scrobble' => 'Voortgang automatisch volgen',
			'trackers.scrobbleDescription' => 'Werk je lijst bij wanneer je een aflevering of film afrondt.',
			'trackers.disconnectConfirm' => ({required Object service}) => '${service} loskoppelen?',
			'trackers.disconnectConfirmBody' => ({required Object service}) => 'Pleya stopt met ${service} bijwerken. Je kunt altijd opnieuw verbinden.',
			'trackers.connectFailed' => ({required Object service}) => 'Kan niet verbinden met ${service}. Probeer opnieuw.',
			'trackers.services.mal' => 'MyAnimeList',
			'trackers.services.anilist' => 'AniList',
			'trackers.services.simkl' => 'Simkl',
			'trackers.deviceCode.title' => ({required Object service}) => 'Pleya activeren op ${service}',
			'trackers.deviceCode.body' => ({required Object url}) => 'Ga naar ${url} en voer deze code in:',
			'trackers.deviceCode.openToActivate' => ({required Object service}) => 'Open ${service} om te activeren',
			'trackers.deviceCode.waitingForAuthorization' => 'Wachten op autorisatie…',
			'trackers.deviceCode.codeCopied' => 'Code gekopieerd',
			'trackers.oauthProxy.title' => ({required Object service}) => 'Aanmelden bij ${service}',
			'trackers.oauthProxy.body' => 'Scan deze QR-code of open de URL op een apparaat.',
			'trackers.oauthProxy.openToSignIn' => ({required Object service}) => '${service} openen om aan te melden',
			'trackers.oauthProxy.urlCopied' => 'URL gekopieerd',
			'trackers.libraryFilter.title' => 'Bibliotheekfilter',
			'trackers.libraryFilter.subtitleAllSyncing' => 'Alle bibliotheken synchroniseren',
			'trackers.libraryFilter.subtitleNoneSyncing' => 'Niets wordt gesynchroniseerd',
			'trackers.libraryFilter.subtitleBlocked' => ({required Object count}) => '${count} geblokkeerd',
			'trackers.libraryFilter.subtitleAllowed' => ({required Object count}) => '${count} toegestaan',
			'trackers.libraryFilter.mode' => 'Filtermodus',
			'trackers.libraryFilter.modeBlacklist' => 'Zwarte lijst',
			'trackers.libraryFilter.modeWhitelist' => 'Witte lijst',
			'trackers.libraryFilter.modeHintBlacklist' => 'Synchroniseer alle bibliotheken behalve die hieronder aangevinkt zijn.',
			'trackers.libraryFilter.modeHintWhitelist' => 'Synchroniseer alleen de hieronder aangevinkte bibliotheken.',
			'trackers.libraryFilter.libraries' => 'Bibliotheken',
			'trackers.libraryFilter.noLibraries' => 'Geen bibliotheken beschikbaar',
			'addServer.addJellyfinTitle' => 'Jellyfin-server toevoegen',
			'addServer.serverUrls' => 'Server-URL\'s',
			'addServer.serverUrlsHelper' => 'Meerdere URL\'s toegestaan, gescheiden door komma\'s.',
			'addServer.findServer' => 'Server zoeken',
			'addServer.searchingLocalServers' => 'Servers in je netwerk zoeken...',
			'addServer.localServers' => 'Servers in je netwerk',
			'addServer.username' => 'Gebruikersnaam',
			'addServer.password' => 'Wachtwoord',
			'addServer.signIn' => 'Inloggen',
			'addServer.change' => 'Wijzigen',
			'addServer.required' => 'Vereist',
			'addServer.couldNotReachServer' => 'Kon de server niet bereiken',
			'addServer.signInFailed' => 'Inloggen mislukt',
			'addServer.quickConnectFailed' => 'Quick Connect mislukt',
			'addServer.addPlexTitle' => 'Inloggen met Plex',
			'addServer.pinExpired' => 'De code is verlopen vóór het inloggen. Probeer het opnieuw.',
			'addServer.duplicatePlexAccount' => 'Al aangemeld bij Plex. Meld je af om van account te wisselen.',
			'addServer.failedToRegisterAccount' => 'Account registreren mislukt',
			'addServer.enterJellyfinUrlError' => 'Voer de URL van je Jellyfin-server in',
			'addServer.enterEmbyUrlError' => 'Voer de URL van je Emby-server in',
			'addServer.addConnectionTitle' => 'Verbinding toevoegen',
			'addServer.addConnectionTitleScoped' => ({required Object name}) => 'Toevoegen aan ${name}',
			'addServer.signInWithPlexCard' => 'Inloggen met Plex',
			'addServer.signInWithPlexCardSubtitle' => 'Autoriseer dit apparaat. Gedeelde servers worden toegevoegd.',
			'addServer.signInWithPlexCardSubtitleScoped' => 'Autoriseer een Plex-account. Home-gebruikers worden profielen.',
			'addServer.connectToJellyfinCard' => 'Verbinden met Jellyfin',
			'addServer.connectToJellyfinCardSubtitle' => 'Voer je server-URL, gebruikersnaam en wachtwoord in.',
			'addServer.connectToJellyfinCardSubtitleScoped' => ({required Object name}) => 'Log in op een Jellyfin-server. Wordt gekoppeld aan ${name}.',
			'addServer.addEmbyTitle' => 'Emby-server toevoegen',
			'addServer.connectToEmbyCard' => 'Verbinden met Emby',
			'addServer.connectToEmbyCardSubtitleScoped' => ({required Object name}) => 'Log in op een Emby-server. Wordt gekoppeld aan ${name}.',
			'addServer.connectToPleyaServerCard' => 'Verbinden met Pleya Server',
			'addServer.connectToPleyaServerCardSubtitle' => 'Je eigen server. Voer het adres in om door te gaan.',
			'addServer.connectToPleyaServerCardSubtitleScoped' => ({required Object name}) => 'Log in op een Pleya Server. Wordt gekoppeld aan ${name}.',
			'addServer.addPleyaServerTitle' => 'Pleya Server toevoegen',
			'addServer.enterPleyaServerUrlError' => 'Voer het adres van je Pleya Server in',
			'addServer.pleyaServerAddressLabel' => 'Serveradres',
			'addServer.pleyaServerAddressHint' => 'http://192.168.1.10:8832',
			'addServer.pleyaServerFindServer' => 'Doorgaan',
			'addServer.pleyaServerChangeServer' => 'Server wijzigen',
			'addServer.pleyaServerSetupTitle' => 'Eerste keer opstarten',
			'addServer.pleyaServerSetupExplainer' => 'Deze server heeft nog geen eigenaar. De installatiecode wordt bij de eerste start op de console getoond.',
			'addServer.pleyaServerSetupCodeLabel' => 'Installatiecode',
			'addServer.pleyaServerCreateOwner' => 'Eigenaar aanmaken',
			'addServer.pleyaServerPasswordTooShort' => 'Kies een wachtwoord van minimaal 8 tekens',
			'addServer.pleyaServerNoPasswordMethod' => 'Deze server accepteert geen inloggen met wachtwoord. Werk Pleya bij naar een versie die deze methode ondersteunt.',
			'addServer.pleyaServerNotFound' => 'Op dit adres antwoordt geen Pleya Server',
			'addServer.pleyaServerOtherVersion' => 'Deze server en deze app begrijpen elkaars versie niet. Werk beide bij en probeer het opnieuw.',
			'addServer.pleyaServerOwnerExists' => 'Deze server heeft al een eigenaar. Je logt in met de gegevens die je net invulde.',
			'addServer.pleyaServerWrongCredentials' => 'Die gebruikersnaam en dat wachtwoord komen niet overeen',
			'addServer.pleyaServerSetupCodeInvalid' => 'Die installatiecode is ongeldig of verlopen',
			'addServer.pleyaServerTooManyAttempts' => 'Te veel pogingen. Wacht even en probeer het opnieuw.',
			'addServer.pleyaServerTooManyAttemptsWait' => ({required Object seconds}) => 'Te veel pogingen. Probeer het over ${seconds} s opnieuw.',
			'addServer.pleyaServerConnected' => ({required Object name}) => 'Verbonden met ${name}',
			'addServer.borrowFromAnotherProfile' => 'Lenen van een ander profiel',
			'addServer.borrowFromAnotherProfileSubtitle' => 'Hergebruik de verbinding van een ander profiel. PIN-beveiligde profielen vereisen een PIN.',
			'addLocalFolder.cardTitle' => 'Lokale Map',
			'addLocalFolder.cardSubtitle' => 'Blader door mediabestanden uit een map op je apparaat',
			'addLocalFolder.title' => 'Lokale Map Toevoegen',
			'addLocalFolder.description' => 'Selecteer een map op je apparaat met films of series. Pleya scant de mapstructuur en toont je media.',
			'addLocalFolder.libraryType' => 'Bibliotheektype',
			'addLocalFolder.typeMovies' => 'Films',
			'addLocalFolder.typeTvShows' => 'Series',
			'addLocalFolder.typeMixed' => 'Gemengd',
			'addLocalFolder.directory' => 'Map',
			'addLocalFolder.chooseDirectory' => 'Kies een map…',
			'addLocalFolder.nameLabel' => 'Weergavenaam',
			'addLocalFolder.nameHint' => 'bijv. Mijn Films',
			'addLocalFolder.save' => 'Map toevoegen',
			'addLocalFolder.saveError' => 'Lokale map toevoegen mislukt',
			'addLocalFolder.entriesFound' => ({required Object count}) => '${count} items gevonden in map',
			'pleyaShare.cardTitle' => 'Pleya Share',
			'pleyaShare.cardSubtitle' => 'Verbind met een ander Pleya-apparaat dat media deelt',
			'pleyaShare.hostTitle' => 'Mijn media delen',
			'pleyaShare.hostDescription' => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Houd dit scherm open tijdens het delen.',
			'pleyaShare.hostDescriptionIos' => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Delen blijft actief terwijl je apparaat vergrendeld is.',
			'pleyaShare.howItWorksTitle' => 'Hoe Pleya Share werkt',
			'pleyaShare.howItWorksBody' => 'Eén apparaat is de server: het deelt zijn lokale mappen. Andere Pleya-apparaten koppelen één keer met de QR-code of de 6-cijferige code en kunnen daarna bladeren, streamen en downloaden.\n\n• Op nieuwere apparaten (iOS 26+, de meeste Android-telefoons) vinden apparaten elkaar ook rechtstreeks via Wi-Fi Aware, zonder hotspot of router.\n• Werkt via wifi, een persoonlijke hotspot of een kabel: ethernet-adapters, of USB-C met USB-tethering ingeschakeld op de host (Android, of iPhone naar een computer). Rechtstreeks iPhone-naar-iPad via USB wordt niet ondersteund door iOS. Geen internet nodig.\n• Gekoppelde apparaten maken automatisch opnieuw verbinding — koppelen is maar één keer nodig.\n• Kijkvoortgang en artwork synchroniseren met je Plex- of Jellyfin-account indien beschikbaar.',
			'pleyaShare.hostToggle' => 'Lokale mappen delen',
			'pleyaShare.noLocalFolders' => 'Voeg eerst een lokale map toe — er is nog niets om te delen.',
			'pleyaShare.pairCodeLabel' => 'Koppelcode',
			'pleyaShare.pairCodeHint' => 'Voer deze code in op het andere apparaat. De code verandert na elke geslaagde koppeling.',
			'pleyaShare.regenerateCode' => 'Nieuwe code',
			'pleyaShare.pairedDevices' => 'Gekoppelde apparaten',
			'pleyaShare.noGuests' => 'Nog geen apparaten gekoppeld',
			'pleyaShare.revokeGuest' => 'Apparaat verwijderen',
			'pleyaShare.joinTitle' => 'Verbinden met Pleya Share',
			'pleyaShare.joinDescription' => 'Kies een host op je netwerk of voer het adres in, en typ daarna de 6-cijferige code die op dat apparaat staat.',
			'pleyaShare.hostsFound' => 'Hosts op je netwerk',
			'pleyaShare.searching' => 'Zoeken naar hosts…',
			'pleyaShare.noHostsFound' => 'Geen hosts gevonden. Zet delen aan op het andere apparaat en controleer of beide op hetzelfde netwerk zitten.',
			'pleyaShare.refresh' => 'Opnieuw zoeken',
			'pleyaShare.manualHost' => 'Hostadres (IP)',
			'pleyaShare.codeLabel' => '6-cijferige code',
			'pleyaShare.scanQr' => 'QR-code scannen',
			'pleyaShare.scanQrHint' => 'Richt de camera op de QR-code op het host-apparaat',
			'pleyaShare.cameraPermissionDenied' => 'Camera-toegang is nodig om de QR-code te scannen.',
			'pleyaShare.connect' => 'Verbinden',
			'pleyaShare.pairFailed' => 'Koppelen mislukt. Controleer de code en probeer opnieuw.',
			'pleyaShare.paired' => ({required Object name}) => 'Verbonden met ${name}',
			'pleyaShare.pairUnreachable' => 'Host niet bereikbaar. Controleer het adres en het netwerk.',
			'pleyaShare.addFolder' => 'Lokale map toevoegen',
			'pleyaShare.notificationTitle' => 'Media wordt gedeeld',
			'pleyaShare.notificationText' => 'Andere Pleya-apparaten kunnen je lokale mappen streamen',
			'pleyaShare.hostDescriptionAndroid' => 'Andere Pleya-apparaten op dit netwerk kunnen je lokale mappen bekijken, streamen en downloaden. Delen blijft op de achtergrond draaien met een melding.',
			'pleyaShare.scanningSubnet' => 'Netwerk scannen…',
			'seerr.title' => 'Aanvragen',
			'seerr.hubSubtitle' => 'Vraag films en series aan op je Jellyseerr- of Overseerr-server.',
			'seerr.notConfigured' => 'Niet ingesteld',
			'seerr.serverUrl' => 'Server-URL',
			'seerr.serverUrlHint' => 'https://aanvragen.voorbeeld.nl',
			'seerr.authMode' => 'Inlogmethode',
			'seerr.authPlex' => 'Inloggen met Plex',
			'seerr.authPlexSubtitle' => 'Met één tik via je bestaande Plex-login.',
			'seerr.authLocal' => 'E-mail en wachtwoord',
			'seerr.authApiKey' => 'API-sleutel',
			'seerr.email' => 'E-mail',
			'seerr.password' => 'Wachtwoord',
			'seerr.apiKey' => 'API-sleutel',
			'seerr.apiKeyHint' => 'Te vinden onder Instellingen → Algemeen op je server',
			'seerr.adminAttributionNote' => 'Met een API-sleutel komen aanvragen op naam van de beheerder. Log in met Plex om ze per gebruiker te registreren.',
			'seerr.setupOnDesktopNote' => 'Tip: dit is makkelijker in te stellen op je telefoon of computer.',
			'seerr.testConnection' => 'Verbinding testen',
			'seerr.save' => 'Opslaan',
			'seerr.disconnect' => 'Ontkoppelen',
			'seerr.disconnectConfirm' => 'Aanvraagserver ontkoppelen?',
			'seerr.disconnectConfirmBody' => 'Pleya stuurt geen aanvragen meer. Je kunt altijd opnieuw verbinden.',
			'seerr.connectedAs' => ({required Object name}) => 'Ingelogd als ${name}',
			'seerr.serverVersion' => ({required Object version}) => 'Serverversie ${version}',
			'seerr.permissionAdmin' => 'Beheerder',
			'seerr.permissionManage' => 'Mag aanvragen goedkeuren',
			'seerr.permissionRequest' => 'Mag aanvragen',
			'seerr.request' => 'Aanvragen',
			'seerr.requested' => 'Aangevraagd',
			'seerr.requestAgain' => 'Aanvragen',
			'seerr.processing' => 'Bezig',
			'seerr.partiallyAvailable' => 'Deels beschikbaar',
			'seerr.available' => 'Beschikbaar',
			'seerr.alreadyRequested' => 'Al aangevraagd',
			'seerr.blocklisted' => 'Geblokkeerd',
			'seerr.pending' => 'In afwachting',
			'seerr.approved' => 'Goedgekeurd',
			'seerr.declined' => 'Afgewezen',
			'seerr.failed' => 'Mislukt',
			'seerr.completed' => 'Afgerond',
			'seerr.requestConfirm' => ({required Object title}) => '"${title}" aanvragen?',
			'seerr.requestMovie' => 'Film aanvragen',
			'seerr.requestSuccess' => 'Aangevraagd',
			'seerr.requestFailed' => 'Aanvragen mislukt. Probeer opnieuw.',
			'seerr.selectSeasons' => 'Seizoenen kiezen',
			'seerr.season' => ({required Object number}) => 'Seizoen ${number}',
			'seerr.allSeasons' => 'Alle seizoenen',
			'seerr.seasonsRange' => ({required Object range}) => 'Seizoenen ${range}',
			'seerr.seasonsCount' => ({required Object count}) => '${count} seizoenen',
			'seerr.requestedBy' => ({required Object name}) => 'Aangevraagd door ${name}',
			'seerr.searchPlaceholder' => 'Zoek een film of serie om aan te vragen',
			'seerr.byStreamingService' => 'Per streamingdienst',
			'seerr.showAll' => 'Alles tonen',
			'seerr.fourK' => 'In 4K aanvragen',
			'seerr.fourKBadge' => '4K',
			'seerr.percentMatch' => ({required Object percent}) => '${percent}% match',
			'seerr.quotaRemaining' => ({required Object remaining, required Object limit}) => 'Nog ${remaining} van ${limit} aanvragen',
			'seerr.quotaUnlimited' => 'Onbeperkt aanvragen',
			'seerr.advancedOptions' => 'Geavanceerde opties',
			'seerr.server' => 'Server',
			'seerr.qualityProfile' => 'Kwaliteitsprofiel',
			'seerr.rootFolder' => 'Hoofdmap',
			'seerr.myRequests' => 'Mijn aanvragen',
			'seerr.allRequests' => 'Alle aanvragen',
			'seerr.filterAll' => 'Alle',
			'seerr.filterPending' => 'In afwachting',
			'seerr.filterApproved' => 'Goedgekeurd',
			'seerr.filterAvailable' => 'Beschikbaar',
			'seerr.filterMovies' => 'Films',
			'seerr.filterShows' => 'Series',
			'seerr.approve' => 'Goedkeuren',
			'seerr.decline' => 'Afwijzen',
			'seerr.edit' => 'Bewerken',
			'seerr.cancelRequest' => 'Aanvraag annuleren',
			'seerr.cancelRequestConfirm' => 'Deze aanvraag annuleren?',
			'seerr.discoverTitle' => 'Ontdekken via Aanvragen',
			'seerr.trending' => 'Populair nu',
			'seerr.popularMovies' => 'Populaire films',
			'seerr.popularTv' => 'Populaire series',
			'seerr.upcoming' => 'Binnenkort',
			'seerr.recommendations' => 'Aanbevolen',
			'seerr.cast' => 'Cast',
			'seerr.loadMore' => 'Meer laden',
			'seerr.searchOnSeerr' => 'Niet in je bibliotheek? Zoek op Jellyseerr / Overseerr',
			'seerr.searchOnSeerrShort' => 'Zoeken via Aanvragen',
			'seerr.noResults' => 'Geen resultaten gevonden.',
			'seerr.errorAuth' => 'Inloggen mislukt. Controleer je gegevens.',
			'seerr.errorForbidden' => 'Je hebt hier geen rechten voor.',
			'seerr.errorNetwork' => 'Kan de server niet bereiken. Controleer de URL.',
			'seerr.errorGeneric' => 'Er ging iets mis. Probeer opnieuw.',
			'seerr.kindMovie' => 'Film',
			'seerr.kindShow' => 'Serie',
			'seerr.requestCount' => ({required Object count}) => '${count} aanvragen',
			'seerr.oneRequest' => '1 aanvraag',
			'seerr.railKind' => 'Soort',
			'seerr.railGenre' => 'Genre',
			'seerr.railStatus' => 'Status',
			'seerr.allGenres' => 'Alle genres',
			'seerr.filterDeclined' => 'Afgewezen',
			'seerr.discoverNow' => 'Populair nu',
			'seerr.noRequestsInFilter' => ({required Object status}) => 'Er staat op dit moment niets op ${status}.',
			'seerr.noRequestsYet' => 'Er is nog niets aangevraagd.',
			'seerr.fourKNotAllowedMovie' => '4K is voor films niet toegestaan op dit account.',
			'seerr.fourKNotAllowedShow' => '4K is voor series niet toegestaan op dit account.',
			'seerr.quotaUnknown' => 'Limiet onbekend. De server beslist bij het indienen.',
			'seerr.quotaReached' => 'Je limiet is bereikt. De server neemt nu geen nieuwe aanvraag aan.',
			'seerr.noRequestRight' => 'Dit profiel mag geen aanvragen indienen.',
			'seerr.checkStatus' => 'Status controleren',
			'seerr.requestUncertainTitle' => 'Niet zeker of de aanvraag is aangekomen',
			'seerr.requestUncertainBody' => 'De verbinding viel weg nadat de aanvraag was verstuurd. Controleer eerst de status. Je keuzes blijven staan.',
			'seerr.requestStillAbsent' => 'De server heeft deze aanvraag niet. Je kunt opnieuw indienen.',
			'seerr.statusCheckFailed' => 'De status kon niet worden gelezen. Probeer het opnieuw.',
			'seerr.requestRefusedTitle' => 'De server weigerde de aanvraag',
			'seerr.requestRefusedForbidden' => 'Je hebt hier geen rechten voor, of je limiet is bereikt. Er is niets aangevraagd.',
			'seerr.requestRefusedDuplicate' => 'Deze titel is al aangevraagd. Er is geen tweede aanvraag gemaakt.',
			'seerr.requestDoneBody' => 'De aanvraag staat bij je aanvragen en de status van de titel is opnieuw geladen.',
			'seerr.requestDoneSeasons' => ({required Object seasons}) => 'Aangevraagd: ${seasons}.',
			'seerr.requestSeason' => ({required Object number}) => 'Seizoen ${number} aanvragen',
			'seerr.requestSeasons' => ({required Object count}) => '${count} seizoenen aanvragen',
			'seerr.seasonsChosen' => ({required Object count, required Object total}) => '${count} van ${total} gekozen',
			'seerr.episodeCount' => ({required Object count}) => '${count} afleveringen',
			'seerr.targetUnavailableTitle' => 'Serveropties niet geladen',
			'seerr.targetUnavailableBody' => 'Profiel en hoofdmap konden niet worden opgehaald. Indienen kan met de standaard van de aanvraagserver.',
			'seerr.requestWithServerDefault' => 'Aanvragen met serverstandaard',
			'seerr.no4kServerTitle' => 'Geen 4K-server ingesteld',
			'seerr.no4kServerBody' => 'Zet 4K uit om in HD aan te vragen.',
			'seerr.noDefaultServerTitle' => 'Geen standaardserver voor deze kwaliteit',
			'seerr.noDefaultServerBody' => 'De aanvraagserver heeft geen standaardinstantie waar deze aanvraag heen kan. Vraag de beheerder van de server om er een in te stellen.',
			'seerr.serverDefault' => 'Standaard van de server',
			'seerr.adminOnly' => 'alleen beheerder',
			'seerr.editRequest' => 'Aanvraag bewerken',
			'seerr.saveChange' => 'Wijziging opslaan',
			'seerr.saving' => 'Opslaan...',
			'seerr.qualityFourK' => 'Kwaliteit: 4K',
			'seerr.qualityHd' => 'Kwaliteit: standaard (HD)',
			'seerr.editQualityFixed' => 'De kwaliteit ligt vast na het aanvragen. Annuleer de aanvraag en vraag opnieuw aan om te wisselen.',
			'seerr.editNotPendingTitle' => 'Bewerken kan niet meer',
			'seerr.editNotPendingBody' => 'Alleen een aanvraag in afwachting is aan te passen. Daarna beslist de server.',
			'seerr.editNothingToEdit' => 'Aan deze aanvraag kun je hier niets wijzigen.',
			'seerr.editForbiddenTitle' => 'Je hebt hier geen rechten voor',
			'seerr.editForbiddenBody' => 'De server weigerde de wijziging. De aanvraag staat nog zoals hij stond.',
			'seerr.editUncertainTitle' => 'Niet zeker of de wijziging is opgeslagen',
			'seerr.editUncertainBody' => 'De verbinding viel weg nadat de wijziging was verstuurd. Controleer eerst de status. Je keuze blijft staan.',
			'seerr.editStillOld' => 'De server heeft nog de oude aanvraag. Je kunt opnieuw opslaan.',
			'seerr.editNothingSaved' => 'De server heeft niets gewijzigd: geen van de gekozen seizoenen is nog aan te vragen.',
			'seerr.editKeepOneSeason' => 'Kies minstens één seizoen. Annuleer de aanvraag om alles te laten vervallen.',
			'seerr.editSaved' => 'Wijziging opgeslagen',
			'seerr.editLoadFailed' => 'De aanvraag kon niet worden gelezen.',
			'seerr.inThisRequest' => 'In deze aanvraag',
			'seerr.openTitle' => 'Titel openen',
			'seerr.moreActions' => 'Meer acties',
			'seerr.actionsNotPending' => 'Deze aanvraag is niet meer in afwachting, dus er valt niets te beslissen.',
			'seerr.actionsNoRight' => 'Je hebt geen rechten om deze aanvraag te wijzigen.',
			'seerr.ownRequest' => 'jouw aanvraag',
			'seerr.actionBusy' => 'Bezig',
			'seerr.actionFailed' => 'De actie is mislukt. De lijst is opnieuw geladen.',
			'seerr.actionUncertain' => 'Niet zeker of de actie is uitgevoerd. De lijst is opnieuw geladen.',
			'seerr.requestCancelled' => 'Aanvraag geannuleerd',
			'seerr.countsOwnScopeNote' => 'Aantallen zijn alleen bekend voor alle aanvragen.',
			'seerr.countsNotLoaded' => 'Aantallen niet geladen.',
			'seerr.filterUnsupportedTitle' => ({required Object status}) => 'Deze server kan niet filteren op ${status}',
			'seerr.filterUnsupportedBody' => 'Hij antwoordde met aanvragen in een andere status. Kies een ander filter.',
			'seerr.ownScopeUnknown' => 'Je aanvraagaccount is niet bekend. Verbind Aanvragen opnieuw in de instellingen.',
			'seerr.noOwnRequestsYet' => 'Je hebt nog niets aangevraagd.',
			'seerr.discoverAction' => 'Ontdekken',
			'seerr.loadMoreFailed' => 'Meer laden mislukt',
			'seerr.myRequest' => 'Mijn aanvraag',
			'seerr.refreshStatus' => 'Status verversen',
			'seerr.requestMoreSeasons' => 'Meer seizoenen aanvragen',
			'seerr.openInLibrary' => 'Openen in bibliotheek',
			'seerr.searchInLibrary' => 'Zoeken in bibliotheek',
			'seerr.statusNotRefreshed' => 'Status niet ververst. Wat je ziet kan verouderd zijn.',
			'seerr.requestDeclinedNote' => 'Je aanvraag is afgewezen.',
			'seerr.notConfiguredBody' => 'Koppel een Jellyseerr- of Overseerr-server om titels aan te vragen.',
			'seerr.setUp' => 'Instellen',
			'seerr.searchIncomplete' => 'Aanvragen antwoordde niet. Alleen je bibliotheek is doorzocht.',
			'seerr.viaRequests' => 'Via Aanvragen',
			'seerr.searchIncompleteTitle' => 'Aanvragen kon niet zoeken',
			'seerr.editNotAllSaved' => 'De server heeft de wijziging niet opgeslagen zoals gevraagd. Controleer je keuze en sla opnieuw op.',
			'seerr.statusNotProven' => 'Het antwoord van de server laat niet zien of het is aangekomen. Er wordt niets opnieuw verstuurd tot dat duidelijk is.',
			'seerr.statusUnknownBadge' => 'Status onbekend',
			'seerr.storedTargetUnlisted' => 'Het opgeslagen doel wordt niet meer door de server aangeboden. Het blijft zoals het is, tenzij je een ander kiest.',
			'seerr.filterUnsupportedBySource' => 'Aanvragen kan niet op deze status filteren. Daarom staat er geen lijst onder die naam.',
			'seerr.railScope' => 'Bereik',
			'seerr.requestNotInOwnList' => 'Die aanvraag staat niet meer in je eigen lijst. Hij is mogelijk afgehandeld of verwijderd.',
			'seerr.cockpit.waitingOnYou' => 'Wacht op jou',
			'seerr.cockpit.waitingForApproval' => 'Wacht op goedkeuring',
			'seerr.cockpit.inProgress' => 'Onderweg',
			'seerr.cockpit.handled' => 'Afgehandeld',
			'seerr.cockpit.oldestFirst' => 'oudste eerst',
			'seerr.cockpit.tilePending' => 'wachten op jou',
			'seerr.cockpit.tileInProgress' => 'onderweg',
			'seerr.cockpit.tileIssues' => 'meldingen open',
			'seerr.cockpit.approveSelected' => ({required Object n}) => '${n} goedkeuren',
			'seerr.cockpit.approvedMany' => ({required Object n}) => '${n} goedgekeurd',
			'seerr.cockpit.approvedSome' => ({required Object ok, required Object failed}) => '${ok} goedgekeurd, ${failed} niet',
			'seerr.cockpit.swipeHint' => 'Veeg rechts om goed te keuren, links om af te wijzen',
			'seerr.cockpit.declineConfirm' => 'Deze aanvraag afwijzen?',
			'seerr.cockpit.select' => ({required Object title}) => '${title} selecteren',
			'seerr.cockpit.ageDays' => ({required Object n}) => '${n} d',
			'seerr.cockpit.ageHours' => ({required Object n}) => '${n} u',
			_ => null,
		} ?? switch (path) {
			'seerr.cockpit.ageMinutes' => ({required Object n}) => '${n} m',
			'seerr.cockpit.factSeasons' => 'Seizoenen',
			'seerr.cockpit.factQuality' => 'Kwaliteit',
			'seerr.cockpit.factRequested' => 'Aangevraagd',
			'seerr.cockpit.factInPleya' => 'Al in Pleya',
			'seerr.cockpit.factLimit' => ({required Object name}) => 'Limiet ${name}',
			'seerr.cockpit.limitUsed' => ({required Object used, required Object limit}) => '${used} van ${limit} gebruikt',
			'seerr.cockpit.qualityStandard' => 'Standaard',
			'seerr.cockpit.inPleyaNo' => 'Nog niet',
			'seerr.cockpit.inPleyaPartly' => 'Deels',
			'seerr.cockpit.inPleyaYes' => 'Ja',
			'seerr.cockpit.toCheck' => 'Nog na te gaan',
			'tautulli.title' => 'Tautulli',
			'tautulli.subtitle' => 'Tautulli houdt bij wie wat kijkt op je Plex-server. Koppel hem om kijkers, statistieken en live activiteit in Pleya te zien.',
			'tautulli.adminOnlyNote' => 'Tautulli heeft één sleutel die zijn hele beheer-API opent, dus die blijft op dit toestel en alleen jij ziet wat hij meldt. De mensen met wie je je server deelt merken er niets van en hoeven niets in te stellen.',
			'tautulli.useHistoryForRecommendations' => 'Kijkgeschiedenis gebruiken voor aanbevelingen',
			'tautulli.useHistoryForRecommendationsDescription' => 'Gebruikt kijkgeschiedenis van deze Tautulli-server om persoonlijke aanbevelingen te verbeteren voor elk profiel op dit apparaat. Elk profiel krijgt alleen zijn eigen geschiedenis en de verwerking blijft lokaal in Pleya.',
			'tautulli.integrationConflictNote' => 'Er zijn twee verschillende Tautulli-koppelingen voor deze server gevonden, dus de kijkgeschiedenis wordt niet gebruikt tot je opnieuw koppelt met de koppeling die je wilt houden.',
			'tautulli.serverUrl' => 'Tautulli-adres',
			'tautulli.serverUrlHint' => 'http://192.168.1.10:8181 of https://tautulli.voorbeeld.nl',
			'tautulli.authMode' => 'Hoe koppelen',
			'tautulli.modeDevice' => 'Apparaat-token',
			'tautulli.modeDeviceHelp' => 'Ga in Tautulli naar Settings, Tautulli Remote App, en registreer een apparaat. Plak het token hier binnen vijf minuten. Je vaste API-key blijft zo buiten de app, en je kunt dit ene apparaat later weer intrekken.',
			'tautulli.modeApiKey' => 'API-key',
			'tautulli.modeApiKeyHelp' => 'De vaste sleutel uit Settings, Web Interface. Die geeft volledige toegang tot Tautulli, dus gebruik hem alleen als het apparaat-token niet lukt.',
			'tautulli.deviceToken' => 'Apparaat-token',
			'tautulli.apiKey' => 'API-key',
			'tautulli.testConnection' => 'Verbinding testen',
			'tautulli.save' => 'Opslaan',
			'tautulli.connected' => 'Verbonden',
			'tautulli.disconnect' => 'Ontkoppelen',
			'tautulli.disconnectConfirm' => 'Tautulli ontkoppelen?',
			'tautulli.disconnectConfirmBody' => 'Pleya vergeet het adres en het token. Kijkers, statistieken en live activiteit verdwijnen tot je opnieuw koppelt.',
			'tautulli.setupOnDesktopNote' => 'Makkelijker op je telefoon of computer: het adres en het token typen lastig met een afstandsbediening.',
			'tautulli.errorNetwork' => 'Tautulli niet bereikbaar. Controleer het adres en of hij vanaf dit toestel te bereiken is.',
			'tautulli.errorAuth' => 'Tautulli weigert deze sleutel.',
			'tautulli.errorTokenExpired' => 'Tautulli weigert dit token. Een apparaat-token is maar vijf minuten geldig, dus maak een nieuwe aan en probeer opnieuw.',
			'tautulli.errorModeMismatch' => 'Tautulli weigert dit token, en het lijkt op je permanente API-sleutel in plaats van op een apparaat-token. Zet hierboven om naar API-sleutel, of registreer een apparaat in Tautulli en plak dat token.',
			'tautulli.errorUrlRequired' => 'Vul het adres van je Tautulli-server in.',
			'tautulli.errorTokenRequired' => 'Vul een token in.',
			'tautulli.errorNotTautulli' => 'Er antwoordt iets op dat adres, maar het is geen Tautulli. Controleer het adres en het basispad, en of er een loginpagina voor staat.',
			'tautulli.errorServer' => ({required Object code}) => 'Tautulli meldt een serverfout (HTTP ${code}).',
			'tautulli.errorGeneric' => 'Koppelen is niet gelukt.',
			'nowWatching.title' => 'Nu aan het kijken',
			'nowWatching.tooltip' => 'Bekijk wie er nu kijkt',
			'nowWatching.streams' => ({required Object count}) => '${count} streams',
			'nowWatching.oneStream' => '1 stream',
			'nowWatching.transcoding' => ({required Object count}) => '${count} transcoderen',
			'nowWatching.directPlay' => 'Direct play',
			'nowWatching.directStream' => 'Direct stream',
			'nowWatching.transcode' => 'Transcoderen',
			'nowWatching.paused' => 'Gepauzeerd',
			'nowWatching.remaining' => ({required Object time}) => '${time} over',
			'nowWatching.watchingNow' => ({required Object name}) => '${name} kijkt dit nu',
			'nowWatching.hardware' => 'Hardware',
			'nowWatching.onLan' => 'Op je netwerk',
			'nowWatching.onWan' => 'Van buiten',
			'nowWatching.unavailable' => 'Tautulli gaf geen antwoord',
			'nowWatching.sidebarLabel' => 'Nu aan het kijken',
			'sourcePicker.playTitle' => 'Kies waar je wilt afspelen',
			'sourcePicker.detailsTitle' => 'Kies een bron voor de details',
			'sourcePicker.availableOnOneServer' => 'Beschikbaar op 1 server',
			'sourcePicker.availableOnManyServers' => ({required Object count}) => 'Beschikbaar op ${count} servers',
			'sourcePicker.oneServerUnchecked' => '1 server kon niet worden gecontroleerd',
			'sourcePicker.manyServersUnchecked' => ({required Object count}) => '${count} servers konden niet worden gecontroleerd',
			'sourcePicker.checkingMoreSources' => 'Meer bronnen controleren…',
			'sourcePicker.lastUsed' => 'Laatst gebruikt',
			'sourcePicker.currentSource' => 'Huidige bron',
			'sourcePicker.unavailable' => 'Niet beschikbaar',
			'sourcePicker.signInRequired' => 'Opnieuw aanmelden vereist',
			'sourcePicker.resumeAt' => ({required Object position}) => 'Hervatten op ${position}',
			'sourcePicker.watched' => 'Bekeken',
			'sourcePicker.noneReachableTitle' => 'Geen bron is momenteel bereikbaar.',
			'sourcePicker.reauthRequiredTitle' => 'Meld je opnieuw aan om deze titel te bereiken.',
			'sourcePicker.manageServers' => 'Servers beheren',
			'sourcePicker.source' => 'Bron',
			'sourcePicker.sourceLabel' => ({required Object source}) => 'Bron: ${source}',
			'sourcePicker.change' => 'Wijzigen',
			'sourcePicker.playbackFailedTitle' => 'Deze bron kon niet worden afgespeeld.',
			'sourcePicker.detailLoadFailedTitle' => 'Deze titel kon niet worden geladen.',
			'sourcePicker.chooseAnotherSource' => 'Andere bron kiezen',
			'sourcePicker.rowSemantics' => ({required Object index, required Object count, required Object description}) => 'Bron ${index} van ${count}: ${description}',
			'sourcePicker.preferredServer' => 'Voorkeursserver',
			'sourcePicker.setPreferredServer' => ({required Object server}) => 'Altijd ${server} gebruiken',
			'sourcePicker.playOnServer' => ({required Object server}) => 'Afspelen op ${server}',
			'unifiedCatalog.moviesTitle' => 'Films',
			'unifiedCatalog.seriesTitle' => 'Series',
			'unifiedCatalog.sources' => ({required Object count}) => '${count} bronnen',
			'unifiedCatalog.allSources' => 'Alle bronnen',
			'unifiedCatalog.oneSource' => '1 bron',
			'unifiedCatalog.seasons' => ({required Object count}) => '${count} seizoenen',
			'unifiedCatalog.oneSeason' => '1 seizoen',
			'unifiedCatalog.titleCount' => ({required Object count}) => '${count} titels',
			'unifiedCatalog.oneTitle' => '1 titel',
			'unifiedCatalog.titlesLoaded' => ({required Object count}) => '${count} titels geladen',
			'unifiedCatalog.jumpTo' => 'Spring naar',
			'unifiedCatalog.loadMore' => 'Meer laden',
			'unifiedCatalog.loadingMore' => 'Meer laden…',
			'unifiedCatalog.sort.title' => 'Sorteren',
			'unifiedCatalog.sort.titleAsc' => 'Titel A–Z',
			'unifiedCatalog.sort.titleDesc' => 'Titel Z–A',
			'unifiedCatalog.sort.recentlyAdded' => 'Recent toegevoegd',
			'unifiedCatalog.sort.oldestAdded' => 'Oudst toegevoegd',
			'unifiedCatalog.sort.latestEpisode' => 'Nieuwste aflevering',
			'unifiedCatalog.sort.newestRelease' => 'Nieuwste release',
			'unifiedCatalog.sort.oldestRelease' => 'Oudste release',
			'unifiedCatalog.sort.yearNewest' => 'Nieuwste jaar',
			'unifiedCatalog.sort.yearOldest' => 'Oudste jaar',
			'unifiedCatalog.sort.recentlyWatched' => 'Recent bekeken',
			'unifiedCatalog.sort.fields.title' => 'Titel',
			'unifiedCatalog.sort.fields.year' => 'Jaar',
			'unifiedCatalog.sort.fields.releaseDate' => 'Releasedatum',
			'unifiedCatalog.sort.fields.criticRating' => 'Critici',
			'unifiedCatalog.sort.fields.audienceRating' => 'Publiek',
			'unifiedCatalog.sort.fields.userRating' => 'Waardering',
			'unifiedCatalog.sort.fields.contentRating' => 'Leeftijd',
			'unifiedCatalog.sort.fields.duration' => 'Duur',
			'unifiedCatalog.sort.fields.progress' => 'Voortgang',
			'unifiedCatalog.sort.fields.plays' => 'Afgespeeld',
			'unifiedCatalog.sort.fields.addedAt' => 'Toegevoegd',
			'unifiedCatalog.sort.fields.lastContentAdded' => 'Nieuwste aflevering',
			'unifiedCatalog.sort.fields.recentlyWatched' => 'Bekeken',
			'unifiedCatalog.sort.fields.resolution' => 'Resolutie',
			'unifiedCatalog.sort.pageTitle' => 'Sorteren op',
			'unifiedCatalog.rail.sources' => 'Bronnen',
			'unifiedCatalog.rail.noFilters' => 'Geen',
			'unifiedCatalog.rail.filtersActive' => ({required Object count}) => '${count} actief',
			'unifiedCatalog.filters.title' => 'Filters',
			'unifiedCatalog.filters.status' => 'Status',
			'unifiedCatalog.filters.genre' => 'Genre',
			'unifiedCatalog.filters.year' => 'Jaar',
			'unifiedCatalog.filters.contentRating' => 'Leeftijd',
			'unifiedCatalog.filters.servers' => 'Servers',
			'unifiedCatalog.filters.libraries' => 'Bibliotheken',
			'unifiedCatalog.filters.apply' => 'Toepassen',
			'unifiedCatalog.filters.clearAll' => 'Alles wissen',
			'unifiedCatalog.filters.all' => 'Alle',
			'unifiedCatalog.filters.unwatched' => 'Niet bekeken',
			'unifiedCatalog.filters.inProgress' => 'Actief bezig',
			'unifiedCatalog.filters.watched' => 'Bekeken',
			'unifiedCatalog.filters.unsupported' => 'Niet beschikbaar voor de huidige bronnen',
			'unifiedCatalog.filters.someUnavailable' => 'Sommige filters zijn niet beschikbaar voor de geselecteerde bronnen',
			'unifiedCatalog.filters.noValues' => 'Niets om uit te kiezen',
			'unifiedCatalog.filters.activeCount' => ({required Object count}) => '${count} actief',
			'unifiedCatalog.filters.decade' => 'Decennium',
			'unifiedCatalog.filters.quick.all' => 'Alles',
			'unifiedCatalog.filters.quick.hdr' => 'HDR',
			'unifiedCatalog.filters.quick.dolbyVision' => 'Dolby Vision',
			'unifiedCatalog.filters.quick.hdr10Plus' => 'HDR10+',
			'unifiedCatalog.filters.quick.atmos' => 'Atmos',
			'unifiedCatalog.filters.quick.unwatched' => 'Ongekeken',
			'unifiedCatalog.filters.quick.inProgress' => 'Bezig',
			'unifiedCatalog.filters.quick.unmatched' => 'Niet gekoppeld',
			'unifiedCatalog.filters.quick.duplicates' => 'Dubbel',
			'unifiedCatalog.filters.quick.watched' => 'Bekeken',
			'unifiedCatalog.filters.pageTitle' => 'Filteren op',
			'unifiedCatalog.states.emptyTitle' => 'Deze catalogus is leeg',
			'unifiedCatalog.states.emptyBody' => 'Geen zichtbare bibliotheek bevat iets voor deze pagina.',
			'unifiedCatalog.states.filterEmptyTitle' => 'Niets voldoet aan deze filters',
			'unifiedCatalog.states.filterEmptyBody' => 'Wis een filter om meer titels te zien.',
			'unifiedCatalog.states.clearFilters' => 'Filters wissen',
			'unifiedCatalog.states.errorTitle' => 'De catalogus kon niet worden geladen',
			'unifiedCatalog.states.errorBody' => 'Geen enkele server antwoordde. Controleer je verbinding en probeer het opnieuw.',
			'unifiedCatalog.states.partialOne' => '1 bibliotheek antwoordde niet',
			'unifiedCatalog.states.partialMany' => ({required Object count}) => '${count} bibliotheken antwoordden niet',
			'unifiedCatalog.semantics.watched' => 'Bekeken',
			'unifiedCatalog.semantics.inProgress' => 'Bezig',
			'unifiedCatalog.semantics.loadingMore' => 'Meer titels laden',
			'unifiedCatalog.discovery.allMovies' => 'Alle films',
			'unifiedCatalog.discovery.allSeries' => 'Alle series',
			'unifiedCatalog.discovery.episodeLabel' => ({required Object season, required Object episode}) => 'S${season} A${episode}',
			'unifiedCatalog.discovery.partial' => 'Niet alle bronnen antwoordden',
			'unifiedCatalog.discovery.emptyTitle' => 'Nog niets te ontdekken',
			'unifiedCatalog.discovery.emptyBody' => 'Geen zichtbare bibliotheek heeft hier iets te tonen.',
			'unifiedCatalog.discovery.semantics.section' => ({required Object title, required Object count}) => '${title}, ${count} titels',
			'unifiedCatalog.discovery.semantics.position' => ({required Object position, required Object count}) => '${position} van ${count}',
			'unifiedCatalog.discovery.semantics.viewAllMovies' => 'Alle films bekijken, opent de volledige catalogus',
			'unifiedCatalog.discovery.semantics.viewAllSeries' => 'Alle series bekijken, opent de volledige catalogus',
			'unifiedCatalog.home.featured' => 'Uitgelicht',
			'unifiedCatalog.homeRows.customize' => 'Home aanpassen',
			'unifiedCatalog.homeRows.customizeSubtitle' => 'Verplaats of verberg rijen, of maak er een van een filter',
			'unifiedCatalog.homeRows.customizeIntro' => 'Verplaats, verberg of bewerk je rijen. Uitgelicht en Verder kijken blijven staan waar ze staan.',
			'unifiedCatalog.homeRows.featured' => 'Uitgelicht',
			'unifiedCatalog.homeRows.alwaysFirst' => 'Altijd bovenaan',
			'unifiedCatalog.homeRows.alwaysSecond' => 'Altijd tweede',
			'unifiedCatalog.homeRows.fixed' => 'vast',
			'unifiedCatalog.homeRows.done' => 'Klaar',
			'unifiedCatalog.homeRows.moveUp' => 'Omhoog',
			'unifiedCatalog.homeRows.moveDown' => 'Omlaag',
			'unifiedCatalog.homeRows.hide' => 'Verbergen',
			'unifiedCatalog.homeRows.show' => 'Tonen',
			'unifiedCatalog.homeRows.edit' => 'Bewerken',
			'unifiedCatalog.homeRows.remove' => 'Verwijderen',
			'unifiedCatalog.homeRows.hiddenNote' => 'verborgen',
			'unifiedCatalog.homeRows.emptyNote' => 'leeg',
			'unifiedCatalog.homeRows.shortRow' => 'korte rij',
			'unifiedCatalog.homeRows.ownRow' => 'Eigen rij',
			'unifiedCatalog.homeRows.pleyaRow' => 'Pleya-rij',
			'unifiedCatalog.homeRows.newRow' => 'Nieuwe rij',
			'unifiedCatalog.homeRows.newRowSubtitle' => 'Van een filter op films of series',
			'unifiedCatalog.homeRows.allInCatalog' => ({required Object count, required Object catalog}) => 'Alle ${count}, in ${catalog}',
			'unifiedCatalog.homeRows.wizardTitle' => 'Nieuwe rij',
			'unifiedCatalog.homeRows.wizardEditTitle' => 'Rij bewerken',
			'unifiedCatalog.homeRows.stepName' => 'Naam en soort',
			'unifiedCatalog.homeRows.stepFilters' => 'Filters',
			'unifiedCatalog.homeRows.stepPreview' => 'Voorbeeld',
			'unifiedCatalog.homeRows.stepNameBody' => 'Een rij toont de films of series die aan een filter voldoen.',
			'unifiedCatalog.homeRows.stepFiltersBody' => 'Dezelfde keuzes als in de volledige catalogus. Elke regel opent zijn eigen lijst.',
			'unifiedCatalog.homeRows.stepPreviewBody' => 'Zo komt de rij op Home te staan.',
			'unifiedCatalog.homeRows.kind' => 'Soort',
			'unifiedCatalog.homeRows.name' => 'Naam',
			'unifiedCatalog.homeRows.nameHint' => 'Laat leeg en de naam volgt het filter, en blijft dat volgen.',
			'unifiedCatalog.homeRows.status' => 'Status',
			'unifiedCatalog.homeRows.genre' => 'Genre',
			'unifiedCatalog.homeRows.year' => 'Jaar',
			'unifiedCatalog.homeRows.sources' => 'Bronnen',
			'unifiedCatalog.homeRows.sorting' => 'Sortering',
			'unifiedCatalog.homeRows.allYears' => 'Alle jaren',
			'unifiedCatalog.homeRows.next' => 'Volgende',
			'unifiedCatalog.homeRows.back' => 'Terug',
			'unifiedCatalog.homeRows.addRow' => 'Rij toevoegen',
			'unifiedCatalog.homeRows.saveRow' => 'Rij opslaan',
			'unifiedCatalog.homeRows.adjustFilters' => 'Filters aanpassen',
			'unifiedCatalog.homeRows.landsBelowContinue' => 'Komt direct onder Verder kijken. Je kunt hem daarna verplaatsen in Home aanpassen.',
			'unifiedCatalog.homeRows.emptyPreviewTitle' => 'Niets voldoet aan dit filter',
			'unifiedCatalog.homeRows.emptyPreviewBody' => 'Maak het filter ruimer, of kies een andere sortering.',
			'unifiedCatalog.homeRows.morePosters' => ({required Object count}) => '+${count}',
			'unifiedCatalog.homeRows.dragIntro' => 'Sleep aan het handvat om te verplaatsen. Uitgelicht en Verder kijken blijven staan waar ze staan.',
			'unifiedCatalog.homeRows.dragIntroTablet' => 'Sleep aan het handvat om te verplaatsen. Tik op een eigen rij om hem te bewerken.',
			'unifiedCatalog.homeRows.dragIntroDesktop' => 'Sleep een rij met de muis naar zijn nieuwe plek. Uitgelicht en Verder kijken blijven staan waar ze staan.',
			'unifiedCatalog.homeRows.sectionFixed' => 'Vast',
			'unifiedCatalog.homeRows.sectionYours' => 'Jouw rijen',
			'unifiedCatalog.homeRows.onHomeCount' => ({required Object shown, required Object total}) => '${shown} van ${total} op Home',
			'unifiedCatalog.homeRows.titlesCount' => ({required Object count}) => '${count} titels',
			'unifiedCatalog.homeRows.sourcesCount' => ({required Object count}) => '${count} bronnen',
			'unifiedCatalog.homeRows.optInNote' => 'standaard uit',
			'unifiedCatalog.homeRows.onlyPlex' => 'alleen Plex',
			'unifiedCatalog.homeRows.hideOnHome' => 'Verbergen op Home',
			'unifiedCatalog.homeRows.showOnHome' => 'Tonen op Home',
			'unifiedCatalog.homeRows.allInCatalogMenu' => ({required Object catalog}) => 'Alle in ${catalog}',
			'unifiedCatalog.homeRows.moreActions' => 'Meer acties',
			'unifiedCatalog.homeRows.dragHandle' => 'Verplaatsen',
			'unifiedCatalog.homeRows.rowPosition' => ({required Object position, required Object total}) => 'Rij ${position} van ${total}',
			'unifiedCatalog.homeRows.removeTitle' => 'Rij verwijderen?',
			'unifiedCatalog.homeRows.removeBody' => ({required Object name}) => '${name} verdwijnt van Home. De titels zelf blijven staan. Dit kun je niet ongedaan maken.',
			'unifiedCatalog.homeRows.stepOf' => ({required Object step}) => 'Stap ${step} van 3',
			'unifiedCatalog.homeRows.close' => 'Sluiten',
			'unifiedCatalog.homeRows.editRowTitle' => ({required Object name}) => '${name} bewerken',
			'unifiedCatalog.homeRows.pickRowToEdit' => 'Tik op een eigen rij om hem te bewerken, of maak een nieuwe.',
			'unifiedCatalog.onePlay' => '1 keer',
			'unifiedCatalog.plays' => ({required Object count}) => '${count} keer',
			'tvNavigation.activeDestination' => 'huidige sectie',
			'tvNavigation.attentionRequired' => 'vereist aandacht',
			'tvMyPleya.groupContent' => 'Mijn content',
			'tvMyPleya.groupSources' => 'Bibliotheken en bronnen',
			'tvMyPleya.groupPleya' => 'Pleya',
			'tvMyPleya.serversOnline' => ({required Object online, required Object total}) => '${online} van ${total} servers online',
			'tvMyPleya.noServers' => 'Geen servers verbonden',
			'tvMyPleya.statusOnline' => 'Online',
			'tvMyPleya.servers' => 'Servers',
			'tvMyPleya.activity' => 'Activiteit',
			'tvMyPleya.logs' => 'Logboeken',
			'tvMyPleya.watchlistSubtitle' => 'Bewaarde films en series',
			'tvMyPleya.requestsSubtitle' => 'Verzoeken en ontdekken',
			'tvMyPleya.downloadsSubtitle' => 'Offline en synchronisatieregels',
			'tvMyPleya.librariesSubtitle' => 'Media, collecties, afspeellijsten',
			'tvMyPleya.libraryManagementSubtitle' => 'Mediabibliotheken beheren',
			'tvMyPleya.collectionsSubtitle' => 'Collecties uit je bibliotheken',
			'tvMyPleya.playlistsSubtitle' => 'Afspeellijsten van verbonden servers',
			'tvMyPleya.serversSubtitle' => 'Verbindingen en lokale bronnen',
			'tvMyPleya.activitySubtitle' => 'Nu aan het kijken',
			'tvMyPleya.watchTogetherSubtitle' => 'Kijk gelijk met vrienden',
			'tvMyPleya.settingsSubtitle' => 'Weergave, speler, trackers',
			'tvMyPleya.logsSubtitle' => 'Logbestanden en crashrapportage',
			'tvMyPleya.aboutSubtitle' => 'Versie en licenties',
			'tvMyPleya.logoutSubtitle' => 'Afmelden op dit apparaat',
			'tvMyPleya.semantics.tile' => ({required Object title, required Object subtitle}) => '${title}. ${subtitle}',
			'tvMyPleya.semantics.tileWithCount' => ({required Object title, required Object subtitle, required Object count}) => '${title}. ${subtitle}. ${count}',
			'tvMyPleya.libraryCount' => ({required Object count}) => '${count} bibliotheken',
			'tvMyPleya.eyebrow' => 'Jouw persoonlijke ruimte',
			'tvMyPleya.heading' => ({required Object name}) => 'Jouw wereld, ${name}.',
			'tvMyPleya.headingNoName' => 'Jouw wereld.',
			'tvMyPleya.subline' => 'Bewaar wat je mooi vindt. Vind het moeiteloos terug.',
			'tvMyPleya.bigPEyebrow' => 'Big P · jouw assistent',
			'tvMyPleya.bigPTitle' => 'Wat wil je kijken?',
			'tvMyPleya.bigPSubtitle' => 'Vraag, ontdek en vind sneller iets goeds.',
			'tvMyPleya.bigPAction' => 'Vraag Big P',
			'tvMyPleya.quickLinks' => 'Snel naar',
			'tvAccountMenu.title' => 'Profiel',
			'tvAccountMenu.signedInAs' => ({required Object name}) => 'Je bent ingelogd als ${name}',
			'tvAccountMenu.switchProfile' => 'Wissel profiel',
			'tvAccountMenu.switchProfileSubtitle' => 'Kies een ander profiel',
			'tvAccountMenu.logout' => 'Uitloggen',
			'tvAccountMenu.logoutSubtitle' => 'Bevestig voordat je uitlogt',
			'tvOfflineHome.title' => 'Geen server bereikbaar',
			'tvOfflineHome.body' => 'Geen van je servers reageert nu. Verbind opnieuw zodra een van hen weer online is. Mijn Pleya en Instellingen blijven ondertussen bereikbaar.',
			'tvOfflineHome.manageServers' => 'Servers beheren',
			'tvContextMenu.title' => 'Acties',
			'tvContextMenu.menuSemantics' => ({required Object index, required Object count, required Object label}) => 'Actie ${index} van ${count}: ${label}',
			'tvContextMenu.noUsableSource' => 'Er is momenteel geen bron bereikbaar, dus dit kan nu niet worden gewijzigd.',
			'tvContextMenu.doneOnAll' => ({required Object count}) => 'Gereed op alle ${count} bronnen',
			'tvContextMenu.doneOnSome' => ({required Object done, required Object total}) => 'Gereed op ${done} van ${total} bronnen. De rest wordt opnieuw geprobeerd zodra ze weer online zijn.',
			'tvContextMenu.doneOnSomeNoRetry' => ({required Object done, required Object total}) => 'Gereed op ${done} van ${total} bronnen.',
			'tvContextMenu.failed' => 'Dat is niet gelukt',
			'tvContextMenu.moreInfo' => 'Meer info',
			'tvContextMenu.changeSource' => 'Bron wijzigen',
			'languageSettings.title' => 'Taal en ondertitels',
			'languageSettings.description' => 'Audio- en ondertiteltalen, en de series die hun eigen keuze houden',
			'languageSettings.globalHeader' => 'Algemeen',
			'languageSettings.globalOwner' => ({required Object name}) => 'Pleya-profiel ${name} · geldt voor alle content zonder eigen serievoorkeur',
			'languageSettings.globalOwnerNoProfile' => 'Pleya-profiel · geldt voor alle content zonder eigen serievoorkeur',
			'languageSettings.audio' => 'Audio',
			'languageSettings.audioFallbackNote' => 'Ontbreekt de taal, dan de standaardtrack van het bestand',
			'languageSettings.subtitles' => 'Ondertitels',
			'languageSettings.subtitlesNote' => 'Voorkeurstaal voor alle content',
			'languageSettings.subtitleFallback' => 'Fallback ondertitels',
			'languageSettings.subtitleFallbackNote' => 'Ontbreekt je voorkeurstaal, dan deze. Ontbreekt die ook, dan gaan ondertitels uit',
			'languageSettings.subtitleDisplay' => 'Ondertitels tonen',
			'languageSettings.subtitleDisplayNote' => 'Wanneer ondertitels vanzelf aangaan',
			'languageSettings.subtitleDisplayForeign' => 'Bij vreemde taal',
			'languageSettings.subtitleDisplayAlways' => 'Altijd',
			'languageSettings.subtitleDisplayNever' => 'Nooit automatisch',
			'languageSettings.originalLanguage' => 'Originele taal',
			'languageSettings.noPreference' => 'Geen voorkeur',
			'languageSettings.off' => 'uit',
			'languageSettings.global' => 'globaal',
			'languageSettings.forced' => 'geforceerd',
			'languageSettings.rememberHeader' => 'Onthouden',
			'languageSettings.seriesHeader' => 'Per serie',
			'languageSettings.seriesCount' => ({required Object count}) => '${count} series · ontstaan vanzelf als je tijdens een serie een andere taal kiest',
			'languageSettings.seriesEmpty' => 'Serievoorkeuren ontstaan vanzelf als je tijdens een serie een andere taal kiest.',
			'languageSettings.seriesFootnote' => 'Selecteer een serie om de voorkeur te bekijken of terug te zetten naar de globale voorkeur. Een aflevering die de taal mist, verandert hier niets aan.',
			'languageSettings.seriesFull' => 'De lijst is vol, voor alle profielen samen. Bij een nieuwe keuze valt de oudste weg.',
			'languageSettings.rowLanguages' => ({required Object audio, required Object subtitles}) => 'Audio: ${audio} · Ondertitels: ${subtitles}',
			'languageSettings.rowOrigin' => ({required Object date, required Object episode, required Object device}) => 'Gekozen op ${date} bij ${episode} · ${device}',
			'languageSettings.rowOriginNoEpisode' => ({required Object date, required Object device}) => 'Gekozen op ${date} · ${device}',
			'languageSettings.rowOriginNoDevice' => ({required Object date}) => 'Gekozen op ${date}',
			'languageSettings.sheetOriginEpisode' => ({required Object date, required Object episode, required Object device}) => 'Serievoorkeur, gekozen op ${date} bij ${episode} op ${device}.',
			'languageSettings.sheetOrigin' => ({required Object date}) => 'Serievoorkeur, gekozen op ${date}.',
			'languageSettings.sheetScopeLogical' => 'Geldt overal waar Pleya deze serie als dezelfde herkent.',
			'languageSettings.sheetScopeServer' => 'Geldt op de bron waar je hem koos.',
			'languageSettings.sheetProfileValue' => ({required Object value}) => 'Pleya-profiel: ${value}',
			'languageSettings.useGlobal' => 'Gebruik globale voorkeur',
			'languageSettings.useGlobalNote' => 'wist deze serievoorkeur',
			'languageSettings.sheetFooter' => 'Een andere taal kies je tijdens het kijken, in het infopaneel.',
			'languageSettings.toastRemembered' => ({required Object kind, required Object language, required Object title}) => '${kind}: ${language} · onthouden voor ${title}',
			'languageSettings.toastRememberedDetail' => ({required Object global}) => 'Volgende afleveringen starten zo. Je globale voorkeur blijft ${global}.',
			'languageSettings.toastRememberedDetailNoGlobal' => 'Volgende afleveringen starten zo.',
			'languageSettings.toastSessionOnly' => ({required Object kind, required Object language}) => '${kind}: ${language} · alleen deze keer',
			'languageSettings.toastSessionOnlyDetail' => ({required Object title}) => 'Onthouden per serie staat uit, dus er is niets bewaard voor ${title}.',
			'languageSettings.toastFallback' => ({required Object wanted, required Object kind, required Object actual}) => 'Geen ${wanted} ${kind} in deze aflevering · nu ${actual}',
			'languageSettings.toastFallbackOff' => ({required Object wanted}) => 'Geen ${wanted} ondertitels in deze aflevering · ondertitels uit',
			'languageSettings.toastFallbackDetailSeries' => ({required Object title, required Object wanted}) => 'Je voorkeur voor ${title} blijft ${wanted} en geldt weer zodra een aflevering hem heeft.',
			'languageSettings.toastFallbackDetailGlobal' => ({required Object wanted}) => 'Je globale voorkeur blijft ${wanted} en geldt weer zodra een aflevering hem heeft.',
			'languageSettings.kindAudio' => 'Audio',
			'languageSettings.kindSubtitles' => 'Ondertitels',
			'assistant.household.title' => 'Kinderen in huis',
			'assistant.household.tileNone' => 'Nog geen kinderen ingevoerd',
			'assistant.household.tileCount' => ({required Object n}) => '${n} kinderen',
			'assistant.household.tileOne' => '1 kind',
			'assistant.household.section' => 'Kinderen',
			'assistant.household.count' => ({required Object n}) => '${n} kinderen',
			'assistant.household.countOne' => '1 kind',
			'assistant.household.add' => 'Kind toevoegen',
			'assistant.household.edit' => 'Kind bewerken',
			'assistant.household.note' => 'Alleen op dit toestel. Big P gebruikt dit om voorstellen voor je kinderen te filteren, op elk profiel. De namen gaan nooit naar het AI-model, alleen de leeftijd van het jongste kind.',
			'assistant.household.emptyTitle' => 'Nog geen kinderen',
			'assistant.household.name' => 'Naam',
			'assistant.household.birth' => 'Geboortemaand',
			'assistant.household.month' => 'Maand',
			'assistant.household.year' => 'Jaar',
			'assistant.household.ageYears' => ({required Object n}) => '${n} jaar',
			'assistant.household.ageMonths' => ({required Object n}) => '${n} maanden',
			'assistant.household.ageNewborn' => 'Pas geboren',
			'assistant.household.ageIgnored' => 'Telt niet meer mee',
			'assistant.household.preview' => ({required Object age}) => 'Wordt nu ${age}',
			'assistant.household.save' => 'Bewaar',
			'assistant.household.delete' => 'Verwijderen',
			'assistant.household.deleteTitle' => ({required Object name}) => '${name} verwijderen?',
			'assistant.household.deleteBody' => 'Big P filtert daarna niet meer op dit kind.',
			'assistant.household.deleteLast' => 'Big P vraagt de kinderen daarna opnieuw als je naar je kinderen vraagt.',
			'assistant.household.limit' => 'Maximaal 8 kinderen.',
			'assistant.household.tvHint' => 'Omhoog en omlaag kiest. Rechts gaat naar het jaar, OK naar Bewaar.',
			'assistant.household.cardTitle' => 'Voor welke kinderen?',
			'assistant.household.cardBody' => 'Voeg ze één keer toe. Dan filtert Big P hiermee op elk profiel. Namen en maanden blijven op dit toestel. Het AI-model krijgt alleen de leeftijd van het jongste kind.',
			'assistant.household.cardFull' => 'Er staan al 8 kinderen in huis. Pas ze aan bij Instellingen > Big P > Kinderen in huis.',
			'assistant.household.addAnother' => 'Nog een kind toevoegen',
			'assistant.household.saveAndSearch' => 'Bewaar en zoek verder',
			'assistant.household.months.0' => 'januari',
			'assistant.household.months.1' => 'februari',
			'assistant.household.months.2' => 'maart',
			'assistant.household.months.3' => 'april',
			'assistant.household.months.4' => 'mei',
			'assistant.household.months.5' => 'juni',
			'assistant.household.months.6' => 'juli',
			'assistant.household.months.7' => 'augustus',
			'assistant.household.months.8' => 'september',
			'assistant.household.months.9' => 'oktober',
			'assistant.household.months.10' => 'november',
			'assistant.household.months.11' => 'december',
			'assistant.kids.agesFirst' => 'Ik moet eerst weten hoe oud de kinderen zijn.',
			'assistant.kids.householdFirst' => 'Ik weet nog niet welke kinderen je bedoelt en hoe oud ze zijn, dus ik laat geen titels zien.',
			'assistant.kids.noFit' => 'Ik heb geen titel die bij de leeftijd van de kinderen past. Vraag het me anders.',
			'assistant.kids.header' => 'Pleya vraagt',
			'assistant.kids.title' => 'Hoe oud zijn de kinderen?',
			'assistant.kids.body' => 'Zo houd ik de titels passend. Dit blijft op dit toestel en alleen bij dit profiel.',
			'assistant.kids.age' => ({required Object age}) => '${age} jaar',
			'assistant.kids.save' => 'Bewaar en zoek verder',
			'assistant.memory.stored' => ({required Object value}) => 'Onthouden: ${value}.',
			'assistant.memory.replaced' => ({required Object value}) => 'Vervangen door: ${value}.',
			'assistant.memory.forgotten' => ({required Object value}) => 'Vergeten: ${value}.',
			'assistant.memory.failed' => 'Dat is niet gelukt. Er is niets gewijzigd.',
			'assistant.memory.profileChanged' => 'Dit voorstel hoorde bij een ander profiel. Er is niets gewijzigd.',
			'assistant.memory.off' => 'Het geheugen staat uit. Er is niets gewijzigd.',
			'assistant.memory.changed' => 'Deze herinnering is intussen gewijzigd. Er is niets aangepast.',
			'assistant.memory.kids' => 'Dit is nu een kinderprofiel. Big P gebruikt daar geen geheugen; er is niets gewijzigd.',
			'assistant.memory.storyAsk' => 'Onthouden en een verhaalvraag gaan niet in één keer. Wil je dit onthouden?',
			'assistant.memory.storyOnly' => 'Onthouden en een verhaalvraag gaan niet in één keer. Stel ze los van elkaar.',
			'assistant.memory.refusedAges' => 'Leeftijden van kinderen onthoud ik hier niet. Die stel je in bij Kinderprofiel.',
			'assistant.memory.refusedLanguage' => 'Een taalvoorkeur onthoud ik hier niet. Die stel je in bij de taalinstellingen, onder Taal en ondertitels.',
			'assistant.memory.refusedTooLong' => ({required Object max}) => 'Dat is te lang om te onthouden. Een herinnering is één zin van hoogstens ${max} tekens.',
			'assistant.memory.refusedFull' => 'Het geheugen is vol. Verwijder eerst een herinnering, dan kan ik dit onthouden.',
			'assistant.memory.notStored' => 'Dat heb ik niet onthouden. Er is niets opgeslagen.',
			'assistant.memory.alreadyStored' => 'Dat stond al in je geheugen.',
			'assistant.memory.view' => 'Bekijk geheugen',
			'assistant.memory.card.rememberTitle' => 'Zal ik dit onthouden?',
			'assistant.memory.card.replaceTitle' => 'Zal ik dit vervangen?',
			'assistant.memory.card.forgetTitle' => 'Zal ik dit vergeten?',
			'assistant.memory.card.memory' => 'Herinnering',
			'assistant.memory.card.category' => 'Categorie',
			'assistant.memory.card.disappears' => 'Verdwijnt',
			'assistant.memory.card.fresh' => 'Nieuw',
			'assistant.memory.card.remember' => 'Onthouden',
			'assistant.memory.card.notRemember' => 'Niet onthouden',
			'assistant.memory.card.replace' => 'Vervangen',
			'assistant.memory.card.notReplace' => 'Niet vervangen',
			'assistant.memory.card.forget' => 'Vergeten',
			'assistant.memory.card.notForget' => 'Niet vergeten',
			'assistant.memory.categories.preference' => 'Voorkeuren',
			'assistant.memory.categories.dislike' => 'Niet voor mij',
			'assistant.memory.categories.household' => 'Huishouden',
			'assistant.memory.categories.habit' => 'Kijkgewoonten',
			'assistant.memory.categories.other' => 'Overig',
			'assistant.memory.screen.title' => 'Geheugen',
			'assistant.memory.screen.tileSubtitle' => 'Wat Big P over dit profiel onthoudt',
			'assistant.memory.screen.status.updated' => 'Zojuist bijgewerkt',
			'assistant.memory.screen.status.updatedOn' => ({required Object date}) => 'Bijgewerkt op ${date}',
			'assistant.memory.screen.status.writing' => 'Bijwerken',
			'assistant.memory.screen.status.off' => 'Uit',
			'assistant.memory.screen.status.empty' => 'Nog leeg',
			'assistant.memory.screen.status.waiting' => 'Wacht op je keuze',
			'assistant.memory.screen.status.list' => 'Lijst met herinneringen',
			'assistant.memory.screen.status.kids' => 'Kinderprofiel',
			'assistant.memory.screen.status.error' => 'Niet beschikbaar',
			'assistant.memory.screen.status.asking' => 'Big P denkt na',
			'assistant.memory.screen.sections.overview' => 'Overzicht',
			'assistant.memory.screen.sections.preference' => 'Voorkeuren',
			'assistant.memory.screen.sections.dislike' => 'Niet voor jou',
			'assistant.memory.screen.sections.household' => 'Huishouden',
			'assistant.memory.screen.sections.habit' => 'Kijkgewoonten',
			'assistant.memory.screen.sections.other' => 'Overig',
			'assistant.memory.screen.deeper' => 'Duik dieper',
			'assistant.memory.screen.footer' => ({required Object n}) => 'Dit overzicht is geschreven door Big P op basis van ${n} herinneringen.',
			'assistant.memory.screen.footerOne' => 'Dit overzicht is geschreven door Big P op basis van 1 herinnering.',
			'assistant.memory.screen.footerPartial' => ({required Object n, required Object m}) => 'Dit overzicht is geschreven door Big P op basis van ${n} van je ${m} herinneringen.',
			'assistant.memory.screen.footerManageMenu' => 'De herinneringen zelf beheer je via het menu.',
			'assistant.memory.screen.footerManageList' => 'De herinneringen zelf beheer je bij Herinneringen beheren.',
			'assistant.memory.screen.kidsAgesLine' => 'Leeftijden van kinderen staan bij Kinderprofiel.',
			'assistant.memory.screen.fallbackNote' => 'Big P kon het overzicht nu niet schrijven. Dit zijn je herinneringen.',
			'assistant.memory.screen.ask' => 'Vraag of werk bij',
			'assistant.memory.screen.askTvHint' => 'Opent het toetsenbord of dicteren',
			'assistant.memory.screen.send' => 'Versturen',
			'assistant.memory.screen.dismissAnswer' => 'Antwoord sluiten',
			'assistant.memory.screen.needsSetup' => 'Stel eerst een model in bij Instellingen, Big P.',
			'assistant.memory.screen.askFailed' => 'Big P kon nu niet antwoorden. Probeer het later opnieuw.',
			'assistant.memory.screen.menu.open' => 'Menu',
			'assistant.memory.screen.menu.title' => 'Geheugen',
			'assistant.memory.screen.menu.management' => 'Beheer',
			'assistant.memory.screen.menu.manage' => 'Herinneringen beheren',
			'assistant.memory.screen.menu.use' => 'Geheugen gebruiken',
			'assistant.memory.screen.menu.useOn' => 'Geheugen gebruiken: Aan',
			'assistant.memory.screen.menu.useOff' => 'Geheugen gebruiken: Uit',
			'assistant.memory.screen.menu.useNote' => 'Big P onthoudt wat je hem vraagt te onthouden, voor dit profiel. Herinneringen blijven op dit apparaat tenzij je ze expliciet aan je eigen Pleya Server-account koppelt. Gebruik je een cloudmodel, dan gaan relevante herinneringen mee met je vraag, en voor het overzicht de herinneringen van dit profiel.',
			'assistant.memory.screen.menu.rewrite' => 'Overzicht opnieuw schrijven',
			'assistant.memory.screen.menu.clear' => 'Alle herinneringen wissen',
			'assistant.memory.screen.clearDialog.title' => 'Alle herinneringen wissen?',
			'assistant.memory.screen.clearDialog.body' => 'Big P vergeet alles wat hij over dit profiel heeft onthouden. Dit kan niet ongedaan worden gemaakt.',
			'assistant.memory.screen.clearDialog.confirm' => 'Wissen',
			'assistant.memory.screen.off.title' => 'Geheugen staat uit.',
			'assistant.memory.screen.off.body' => 'Big P onthoudt niets en gebruikt niets. Bestaande herinneringen blijven bewaard tot je ze wist.',
			'assistant.memory.screen.off.turnOn' => 'Geheugen aanzetten',
			'assistant.memory.screen.empty.title' => 'Nog geen herinneringen.',
			'assistant.memory.screen.empty.body' => 'Vertel Big P wat hij over je moet weten, bijvoorbeeld: onthoud dat ik niet van horror houd.',
			'assistant.memory.screen.kids.title' => 'Dit is een kinderprofiel.',
			'assistant.memory.screen.kids.body' => 'Big P gebruikt hier geen geheugen. Je kunt de herinneringen bekijken en wissen.',
			'assistant.memory.screen.error.title' => 'De herinneringen zijn niet te lezen.',
			'assistant.memory.screen.error.body' => 'Er is niets gewijzigd. Probeer het opnieuw.',
			'assistant.memory.screen.list.title' => 'Herinneringen',
			'assistant.memory.screen.list.profile' => ({required Object name}) => 'Profiel ${name}',
			'assistant.memory.screen.list.search' => 'Zoek in herinneringen',
			'assistant.memory.screen.list.searchTv' => 'Zoeken',
			'assistant.memory.screen.list.searchClear' => 'Zoekopdracht wissen',
			'assistant.memory.screen.list.all' => 'Alles',
			'assistant.memory.screen.list.header' => 'Herinneringen',
			'assistant.memory.screen.list.count' => ({required Object n}) => '${n} herinneringen',
			'assistant.memory.screen.list.countOne' => '1 herinnering',
			'assistant.memory.screen.list.countOf' => ({required Object n, required Object m}) => '${n} van ${m} herinneringen',
			'assistant.memory.screen.list.none' => 'Geen herinneringen gevonden.',
			'assistant.memory.screen.list.kidsHeader' => 'Uit je kinderprofiel',
			'assistant.memory.screen.list.kidsAges' => 'Leeftijden kinderen',
			'assistant.memory.screen.list.kidsAgesNote' => 'Beheerd bij Kinderprofiel',
			'assistant.memory.screen.list.and' => 'en',
			_ => null,
		} ?? switch (path) {
			'assistant.memory.screen.list.add' => 'Herinnering toevoegen',
			'assistant.memory.screen.sources.userExplicit' => 'Door jou gevraagd',
			'assistant.memory.screen.sources.assistantConfirmed' => 'Voorgesteld door Big P, door jou bevestigd',
			'assistant.memory.screen.sources.settingsManual' => 'Zelf toegevoegd',
			'assistant.memory.screen.sheet.title' => 'Herinnering',
			'assistant.memory.screen.sheet.addTitle' => 'Herinnering toevoegen',
			'assistant.memory.screen.sheet.text' => 'Tekst',
			'assistant.memory.screen.sheet.hint' => 'Bijvoorbeeld: ik houd niet van horror',
			'assistant.memory.screen.sheet.category' => 'Categorie',
			'assistant.memory.screen.sheet.source' => 'Herkomst',
			'assistant.memory.screen.sheet.created' => 'Toegevoegd op',
			'assistant.memory.screen.sheet.updated' => 'Laatst gewijzigd',
			'assistant.memory.screen.sheet.privacy' => 'Sla geen wachtwoorden of medische gegevens op.',
			'assistant.memory.screen.sheet.deleteTitle' => 'Herinnering verwijderen?',
			'assistant.memory.screen.sheet.deleteBody' => 'Big P vergeet dit. Dit kan niet ongedaan worden gemaakt.',
			'assistant.memory.screen.sheet.readOnly' => 'Op een kinderprofiel kun je herinneringen bekijken en wissen, niet wijzigen.',
			'assistant.memory.screen.codes.exists' => 'Deze herinnering staat er al.',
			'assistant.memory.screen.codes.duplicate' => 'Een andere herinnering zegt dit al.',
			'assistant.memory.screen.codes.empty' => 'Typ eerst een zin.',
			'assistant.memory.screen.codes.tooLong' => ({required Object max}) => 'Te lang. Een herinnering is één zin van hoogstens ${max} tekens.',
			'assistant.memory.screen.codes.notSingleLine' => 'Een herinnering is één regel.',
			'assistant.memory.screen.codes.controlCharacters' => 'Deze tekst bevat tekens die niet kunnen worden opgeslagen.',
			'assistant.memory.screen.codes.ownedKidsAges' => 'Leeftijden van kinderen horen bij Kinderprofiel, niet in het geheugen.',
			'assistant.memory.screen.codes.ownedLanguage' => 'Een taalvoorkeur stel je in bij Taal en ondertitels, niet in het geheugen.',
			'assistant.memory.screen.codes.limitReached' => 'Het geheugen is vol. Verwijder eerst een herinnering.',
			'assistant.memory.screen.codes.notFound' => 'Deze herinnering bestaat niet meer.',
			'assistant.memory.screen.codes.profileGone' => 'Dit profiel is gewisseld of verwijderd. Er is niets gewijzigd.',
			'assistant.memory.screen.codes.storageFailed' => 'Opslaan is niet gelukt. Er is niets gewijzigd.',
			'assistant.memory.sync.title' => 'Sync via Pleya Server',
			'assistant.memory.sync.local' => 'Opgeslagen op dit apparaat',
			'assistant.memory.sync.syncing' => 'Synchroniseren…',
			'assistant.memory.sync.pending' => 'Wijzigingen wachten op synchronisatie',
			'assistant.memory.sync.synced' => 'Wijzigingen bevestigd door de server',
			'assistant.memory.sync.unavailable' => 'Server onbereikbaar of account niet toegestaan',
			'assistant.memory.sync.error' => 'Synchronisatie mislukt. Je lokale herinneringen blijven bewaard.',
			'assistant.memory.sync.conflict' => 'Wijzigingen vragen om jouw keuze',
			'assistant.memory.sync.quarantine' => 'Het servergeheugen is gewijzigd na wissen of herstel. Controleer het voor gebruik.',
			'assistant.memory.sync.account' => 'Kies je eigen Pleya Server-account',
			'assistant.memory.sync.noAccount' => 'Er is geen geschikt Pleya Server-account gekoppeld. Meld je met je eigen account aan op een bijgewerkte server.',
			'assistant.memory.sync.preview' => ({required Object account}) => 'Deze herinneringen delen met ${account}',
			'assistant.memory.sync.previewNote' => 'Bestaande serverherinneringen blijven bewaard. Gezinsherinneringen blijven op dit apparaat. Alleen geselecteerde herinneringen worden gedeeld.',
			'assistant.memory.sync.connect' => 'Bevestigen en synchroniseren',
			'assistant.memory.sync.refresh' => 'Nu synchroniseren',
			'assistant.memory.sync.disconnect' => 'Ontkoppelen',
			'assistant.memory.sync.disconnectNote' => 'Synchronisatie van dit profiel stoppen? Herinneringen blijven op dit apparaat en op de server.',
			'assistant.memory.sync.reviewReset' => 'Herstelde herinneringen bekijken',
			'assistant.memory.sync.acceptReset' => 'Deze serverherinneringen gebruiken',
			'assistant.memory.sync.resetNote' => 'Bevestig dit servergeheugen als nieuwe basis. Oude wachtende wijzigingen worden niet automatisch geüpload.',
			'assistant.memory.sync.localVersion' => 'Dit apparaat',
			'assistant.memory.sync.serverVersion' => 'Server',
			'assistant.memory.sync.keepLocal' => 'Deze versie bewaren',
			'assistant.memory.sync.keepServer' => 'Serverversie gebruiken',
			'assistant.memory.sync.keepBoth' => 'Beide bewaren',
			'assistant.memory.sync.deleted' => 'Verwijderd',
			'assistant.memory.sync.select' => 'Delen',
			'assistant.memory.sync.lastConfirmed' => ({required Object time}) => 'Laatst bevestigd: ${time}',
			'assistant.memory.sync.importLimit' => ({required Object count}) => 'Dit zou ${count} herinneringen op dit apparaat opslaan. Het maximum is 200; verwijder herinneringen voordat je koppelt.',
			'assistant.memory.sync.clearChanged' => 'De server is gewijzigd nadat je om wissen vroeg. Bekijk deze feiten en bevestig het wissen van dit servergeheugen.',
			'assistant.memory.sync.clearServer' => 'Deze serverherinneringen wissen',
			'assistant.memory.sync.clearEverywhere' => 'Alle herinneringen van dit profiel en het gekoppelde Pleya Server-account wissen? Andere gekoppelde apparaten ontvangen de wisactie zodra ze weer verbinden.',
			'assistant.tileTitle' => 'Big P',
			'assistant.tileSubtitle' => 'Pleya Assistant',
			'assistant.providerLabel' => 'AI-provider',
			'assistant.mobile.greeting' => ({required Object name}) => 'Hoi ${name}, wat zoeken we?',
			'assistant.mobile.noModelTitle' => 'Ik heb nog geen brein.',
			'assistant.mobile.noModelBody' => 'Kies een taalmodel, dan zoek ik films, vraag ik titels aan en regel ik je servers.',
			'assistant.mobile.setup' => 'Model instellen',
			'assistant.mobile.icloudNote' => 'Je instelling gaat via je iCloud-sleutelhanger mee naar je iPad en Apple TV.',
			'assistant.mobile.listening' => 'Ik luister…',
			'assistant.mobile.listeningHint' => 'Spreek je vraag in, of typ hem.',
			'assistant.mobile.askFurther' => 'Vraag verder',
			'assistant.mobile.moreTitles' => ({required Object n}) => 'Nog ${n} titels',
			'assistant.mobile.searchAsk' => 'Vraag het Big P',
			'assistant.mobile.faceButton' => 'Big P oproepen',
			'assistant.mobile.notConfirmedYet' => 'Kies eerst: bevestigen of annuleren.',
			'assistant.mobile.newConversation' => 'Nieuw gesprek',
			'assistant.mobile.newConversationShort' => 'Nieuw',
			'assistant.locked.badge' => 'Niet beschikbaar op dit account',
			'assistant.locked.title' => 'Big P staat voor dit account nog niet aan',
			'assistant.locked.body' => 'Met Big P vraag je Pleya om beheertaken uit te voeren, zoals een bibliotheek scannen of een gebruiker aanmaken. Het is een functie van Pleya die op dit account nog niet beschikbaar is.',
			'assistant.locked.note' => 'Je kunt hem hier niet aanzetten of kopen. Zodra je account toegang heeft, opent deze tegel het vraagscherm.',
			'assistant.locked.back' => 'Terug naar Mijn Pleya',
			'assistant.setup.badge' => 'Nog niet ingesteld',
			'assistant.setup.title' => 'Om Big P te gebruiken moet je eerst een AI-provider instellen.',
			'assistant.setup.body' => 'Big P stuurt je vraag naar een taalmodel om te begrijpen wat je bedoelt. Pleya controleert je rechten, vraagt bevestiging bij gevoelige acties en voert ze zelf uit.',
			'assistant.setup.action' => 'Big P instellen',
			'assistant.setup.back' => 'Terug',
			'assistant.idle.greeting' => ({required Object name}) => 'Hoi ${name}, wat moet er gebeuren?',
			'assistant.idle.status' => ({required Object servers}) => 'Klaar voor je vraag · ${servers}',
			'assistant.idle.ask' => 'Vraag Big P',
			'assistant.idle.examplesHeader' => 'Bijvoorbeeld',
			'assistant.examples.tonight.0' => 'Wat uit mijn bibliotheek kan ik vanavond kijken?',
			'assistant.examples.tonight.1' => 'Kies een komedie uit mijn bibliotheek voor vanavond.',
			'assistant.examples.tonight.2' => 'Zoek een spannende film in mijn bibliotheek voor vanavond.',
			'assistant.examples.startSeries.0' => 'Welke serie in mijn bibliotheek kan ik vanavond beginnen?',
			'assistant.examples.forKids.0' => 'Heb ik iets voor de kinderen?',
			'assistant.examples.unwatched.0' => 'Welke films in mijn bibliotheek heb ik nog niet gezien?',
			'assistant.examples.unwatched.1' => 'Welke films staan al lang ongezien in mijn bibliotheek?',
			'assistant.examples.recentlyAdded.0' => 'Wat is er deze week toegevoegd?',
			'assistant.examples.recentlyAdded.1' => 'Welke series zijn onlangs toegevoegd?',
			'assistant.examples.describe.0' => 'Zoek een film over de ruimte.',
			'assistant.examples.describe.1' => 'Ik wil een trage detectiveserie voor een regenachtige zondag.',
			'assistant.examples.trending.0' => 'Wat is er nu populair?',
			'assistant.examples.trending.1' => 'Welke nieuwe films zijn populair die ik nog niet heb?',
			'assistant.examples.request.0' => 'Welke thrillers van dit jaar kan ik aan mijn bibliotheek toevoegen?',
			'assistant.examples.request.1' => 'Zoek een sciencefictionserie die het aanvragen waard is.',
			'assistant.examples.trakt.0' => 'Welke titels van mijn Trakt-kijklijst kan ik hier vanavond kijken?',
			'assistant.examples.history.0' => 'Wat heb ik de laatste tijd gekeken?',
			'assistant.examples.history.1' => 'Geef me een tip op basis van wat ik heb gekeken.',
			'assistant.examples.memory.0' => 'Wat herinner je je over mij?',
			'assistant.examples.watchStats.0' => 'Wie heeft deze week het meest gekeken?',
			'assistant.examples.watchStats.1' => 'Wie kijkt er nu?',
			'assistant.examples.together.0' => 'Wat kan ik vanavond met mijn gezin kijken?',
			'assistant.examples.servers.0' => 'Welke van mijn servers zijn online?',
			'assistant.examples.jobs.0' => 'Welke taken lopen er nu op mijn servers?',
			'assistant.examples.retryJobs.0' => 'Welke taken zijn vandaag mislukt op mijn servers? Start ze opnieuw.',
			'assistant.examples.users.0' => 'Wie heeft toegang tot mijn servers?',
			'assistant.examples.compare.0' => 'Welke films ontbreken tussen mijn servers?',
			'assistant.examples.doctor.0' => 'Controleer mijn bibliotheek op ontbrekende afleveringen.',
			'assistant.examples.doctor.1' => 'Controleer mijn bibliotheek op dubbele films.',
			'assistant.examples.homeRow.0' => 'Maak een Home-rij met actiefilms uit de jaren negentig.',
			'assistant.examples.scan.0' => 'Scan alle filmbibliotheken op al mijn servers.',
			'assistant.examples.playback.0' => 'Waarom hapert deze stream?',
			'assistant.listening.title' => 'Ik luister…',
			'assistant.listening.body' => 'Spreek je vraag in.',
			'assistant.listening.failed' => 'Tekstinvoer mislukt. Probeer opnieuw.',
			'assistant.working.status' => 'Even kijken…',
			'assistant.working.busy' => 'Bezig met je vraag…',
			'assistant.working.stillChecking' => 'Tot nu toe gevonden. Big P controleert nog…',
			'assistant.steps.withServer' => ({required Object server, required Object step}) => '${server} · ${step}',
			'assistant.steps.listServers' => 'Servers controleren',
			'assistant.steps.listLibraries' => 'Bibliotheken ophalen',
			'assistant.steps.findMedia' => 'Titel zoeken',
			'assistant.steps.listJobs' => 'Taken ophalen',
			'assistant.steps.listUsers' => 'Gebruikers ophalen',
			'assistant.steps.scanLibrary' => 'Bibliotheek scannen',
			'assistant.steps.refreshMetadata' => 'Metadata vernieuwen',
			'assistant.steps.cancelJob' => 'Taak stoppen',
			'assistant.steps.retryJob' => 'Taak opnieuw starten',
			'assistant.steps.createUser' => 'Gebruiker aanmaken',
			'assistant.steps.setUserLibraryAccess' => 'Toegang instellen',
			'assistant.steps.removeUser' => 'Gebruiker verwijderen',
			'assistant.steps.searchCatalog' => 'Catalogus doorzoeken',
			'assistant.steps.createHomeRow' => 'Rij op het beginscherm maken',
			'assistant.steps.createCollection' => 'Collectie maken',
			'assistant.steps.compareServers' => 'Servers vergelijken',
			'assistant.steps.watchStats' => 'Kijkcijfers ophalen',
			'assistant.steps.myWatching' => 'Jouw kijkgeschiedenis bekijken',
			'assistant.steps.traktWatchlist' => 'Jouw Trakt-watchlist bekijken',
			'assistant.steps.recommendTogether' => 'Zoeken wat jullie allebei leuk vinden',
			'assistant.steps.requestStatus' => 'Status van aanvragen bekijken',
			'assistant.steps.diagnosePlayback' => 'Afspelen onderzoeken',
			'assistant.steps.changePlayback' => 'Afspelen aanpassen',
			'assistant.steps.diagnoseLibrary' => 'Bibliotheek onderzoeken',
			'assistant.steps.trendingTitles' => 'Kijken wat nu populair is',
			'assistant.steps.similarTitles' => 'Vergelijkbare titels zoeken',
			'assistant.steps.downloadNext' => 'Volgende afleveringen downloaden',
			'assistant.steps.findSubtitles' => 'Ondertitels zoeken',
			'assistant.steps.downloadSubtitle' => 'Ondertitel downloaden',
			'assistant.steps.findRequestTitle' => 'Seerr doorzoeken',
			'assistant.steps.discoverRequestTitles' => 'Passende titels zoeken',
			'assistant.steps.requestTitle' => 'Titel aanvragen',
			'assistant.steps.findTitle' => 'Titel op beschrijving zoeken',
			'assistant.steps.recallMemory' => 'Geheugen raadplegen',
			'assistant.steps.rememberFact' => 'Herinnering klaarzetten',
			'assistant.steps.forgetFact' => 'Vergeten klaarzetten',
			'assistant.steps.fallback' => 'Bezig',
			'assistant.jobs.scanLibrary.running' => 'Scan loopt',
			'assistant.jobs.scanLibrary.done' => 'Scan klaar',
			'assistant.jobs.scanLibrary.failed' => 'Scan mislukt',
			'assistant.jobs.scanLibrary.background' => 'Scan loopt nog op de achtergrond',
			'assistant.jobs.scanLibrary.unknown' => 'Scan: status niet meer vast te stellen',
			'assistant.jobs.retryJob.running' => 'Taak loopt',
			'assistant.jobs.retryJob.done' => 'Taak klaar',
			'assistant.jobs.retryJob.failed' => 'Taak mislukt',
			'assistant.jobs.retryJob.background' => 'Taak loopt nog op de achtergrond',
			'assistant.jobs.retryJob.unknown' => 'Taak: status niet meer vast te stellen',
			'assistant.jobs.kinds.scan_library' => 'Bibliotheek scannen',
			'assistant.jobs.kinds.storage_recheck_roots' => 'Opslag controleren',
			'assistant.result.doneBy' => 'Uitgevoerd door Pleya',
			'assistant.result.notDoneBy' => 'Niet uitgevoerd door Pleya',
			'assistant.result.done' => 'Klaar',
			'assistant.result.cancel' => 'Annuleren',
			'assistant.actions.scanLibrary' => 'Scan gestart',
			'assistant.actions.refreshMetadata' => 'Metadata vernieuwen gestart',
			'assistant.actions.cancelJob' => 'Taak gestopt',
			'assistant.actions.retryJob' => 'Taak opnieuw gestart',
			'assistant.actions.createUser' => 'Gebruiker aangemaakt',
			'assistant.actions.setLibraryAccess' => 'Toegang aangepast',
			'assistant.actions.removeUser' => 'Gebruiker verwijderd',
			'assistant.actions.createHomeRow' => 'Rij aangemaakt',
			'assistant.actions.createCollection' => 'Collectie aangemaakt',
			'assistant.actions.requestTitle' => 'Aanvraag verstuurd',
			'assistant.actions.downloadEpisodes' => 'Download gestart',
			'assistant.actions.downloadSubtitle' => 'Ondertitel gedownload',
			'assistant.actions.changePlayback' => 'Afspelen aangepast',
			'assistant.confirm.header' => 'Pleya vraagt bevestiging',
			'assistant.confirm.titles.scanLibrary' => 'Bibliotheek scannen',
			'assistant.confirm.titles.refreshMetadata' => 'Metadata vernieuwen',
			'assistant.confirm.titles.cancelJob' => 'Taak stoppen',
			'assistant.confirm.titles.retryJob' => 'Taak opnieuw starten',
			'assistant.confirm.titles.createUser' => 'Gebruiker aanmaken',
			'assistant.confirm.titles.setLibraryAccess' => 'Toegang aanpassen',
			'assistant.confirm.titles.removeUser' => 'Gebruiker verwijderen',
			'assistant.confirm.titles.createHomeRow' => 'Rij op het beginscherm maken',
			'assistant.confirm.titles.createCollection' => 'Collectie maken',
			'assistant.confirm.titles.requestTitle' => 'Titel aanvragen',
			'assistant.confirm.titles.downloadEpisodes' => 'Afleveringen downloaden',
			'assistant.confirm.titles.downloadSubtitle' => 'Ondertitel downloaden',
			'assistant.confirm.titles.changePlayback' => 'Afspelen aanpassen',
			'assistant.confirm.user' => 'Gebruiker',
			'assistant.confirm.server' => 'Server',
			'assistant.confirm.access' => 'Toegang',
			'assistant.confirm.allLibraries' => 'Alle bibliotheken',
			'assistant.confirm.titlesLabel' => 'Titels',
			'assistant.confirm.admin' => 'Beheerder',
			'assistant.confirm.yes' => 'Ja',
			'assistant.confirm.no' => 'Nee',
			'assistant.confirm.password' => 'Wachtwoord',
			'assistant.confirm.passwordPlaceholder' => 'Kies een wachtwoord',
			'assistant.confirm.passwordNote' => 'Dit wachtwoord gaat niet naar Big P en niet naar de AI-provider.',
			'assistant.confirm.approve' => 'Bevestigen',
			'assistant.confirm.create' => 'Aanmaken',
			'assistant.notes.plexManagedHomeUser' => 'Beheerde Plex Home-gebruiker, met een share op deze server.',
			'assistant.notes.plexShare' => 'Een share op deze Plex-server.',
			'assistant.notes.plexHomeMember' => 'Lid van je Plex Home. Alleen de share op deze server verandert.',
			'assistant.notes.replacesAllAccess' => 'Vervangt alle bestaande toegang van deze gebruiker op deze server.',
			'assistant.ends.noTools' => 'Big P kan nu niets doen op je servers.',
			'assistant.ends.toolsUnsupported' => 'Dit model kan geen tools gebruiken. Kies een ander model bij de instellingen van Big P.',
			'assistant.ends.stepLimit' => 'Dit kostte te veel stappen. Probeer een kortere vraag.',
			'assistant.ends.notEntitled' => 'Big P is niet beschikbaar op dit account.',
			'assistant.ends.providerUnauthorized' => 'De AI-provider weigert de sleutel. Controleer hem bij de instellingen van Big P.',
			'assistant.ends.providerUnreachable' => 'De AI-provider is niet bereikbaar.',
			'assistant.ends.providerTimeout' => 'De AI-provider antwoordde niet op tijd.',
			'assistant.ends.providerBadResponse' => 'De AI-provider gaf een onverwacht antwoord.',
			'assistant.ends.nothingChanged' => 'Er is niets veranderd.',
			'assistant.ends.modelMissing' => 'Het gekozen model is er niet meer, kies een ander in Big P instellen.',
			'assistant.ends.sourceChanged' => 'Je profiel of serververbinding is gewijzigd. Voer de controle opnieuw uit.',
			'assistant.ends.librariesLoading' => 'De bibliotheken worden nog geladen. Probeer het zo opnieuw.',
			'assistant.ends.unknownLibrary' => 'Die bibliotheek ken ik niet.',
			'assistant.ends.operationUnavailable' => 'Deze opdracht kon niet worden uitgevoerd met de beschikbare serverfuncties.',
			'assistant.ends.permissionDenied' => 'Je hebt geen toestemming voor deze beheeropdracht op de server.',
			'assistant.ends.malformedToolCall' => 'Dat ging mis bij het opzoeken. Probeer het nog eens.',
			'assistant.ends.checkLimit' => 'De controle haalde zijn limiet voordat alles was bekeken. Vraag naar een kleiner deel van de bibliotheek.',
			'assistant.summonHint' => 'Houd Play/Pauze ingedrukt om Big P op te roepen',
			'assistant.contextAction' => 'Vraag Big P',
			'assistant.settings.title' => 'Big P instellen',
			'assistant.settings.providerHeading' => 'Kies waar Big P zijn taalmodel vandaan haalt',
			'assistant.settings.ollamaServer' => 'Ollama-server',
			'assistant.settings.ollamaServerDescription' => 'Draait in je eigen netwerk, bijvoorbeeld op je NAS.',
			'assistant.settings.ollamaCloud' => 'Ollama Cloud',
			'assistant.settings.ollamaCloudDescription' => 'Modellen die Ollama voor je draait.',
			'assistant.settings.openRouter' => 'OpenRouter',
			'assistant.settings.openRouterDescription' => 'Eén sleutel voor modellen van verschillende aanbieders.',
			'assistant.settings.needsAddress' => 'Adres van de server',
			'assistant.settings.needsKey' => 'API-sleutel',
			'assistant.settings.dataNote' => 'Naar de provider gaan je vraag en de namen van bibliotheken, servers en gebruikers die nodig zijn om hem te beantwoorden. Wachtwoorden en tokens blijven in Pleya.',
			'assistant.settings.serverUrl' => 'Adres van de server',
			'assistant.settings.serverUrlHint' => 'http://192.168.1.10:11434',
			'assistant.settings.headerName' => 'Naam extra header (optioneel)',
			'assistant.settings.headerValue' => 'Waarde extra header',
			'assistant.settings.headerHelp' => 'Alleen nodig als de server achter een reverse proxy staat die een eigen header vraagt.',
			'assistant.settings.apiKey' => 'API-sleutel',
			'assistant.settings.fetchModels' => 'Modellen ophalen',
			'assistant.settings.modelsHeading' => 'Kies een model',
			'assistant.settings.modelsHelp' => 'Je ziet alleen modellen die tools kunnen gebruiken.',
			'assistant.settings.noToolModels' => 'Geen enkel model hier kan tools gebruiken. Installeer of kies er een dat het wel kan.',
			'assistant.settings.test' => 'Test verbinding',
			'assistant.settings.testOk' => ({required Object model}) => 'Verbinding werkt met ${model}',
			'assistant.settings.modelMissing' => 'Het gekozen model is niet meer beschikbaar.',
			'assistant.settings.save' => 'Opslaan',
			'assistant.settings.change' => 'Wijzigen',
			'assistant.settings.disable' => 'Big P uitschakelen',
			'assistant.settings.disableConfirm' => 'Big P uitschakelen?',
			'assistant.settings.disableBody' => 'De provider en de sleutel worden van dit apparaat verwijderd. Je kunt Big P altijd opnieuw instellen.',
			'assistant.settings.unreadableTitle' => 'Big P-instelling vervangen?',
			'assistant.settings.unreadableBody' => 'Je iCloud-sleutelhanger heeft een Big P-instelling van een nieuwere Pleya op een ander apparaat. Deze versie kan die niet lezen. Vervangen wijzigt de instelling op al je apparaten.',
			'assistant.settings.replace' => 'Vervangen',
			'assistant.settings.currentModel' => 'Model',
			'assistant.settings.keyStored' => 'Opgeslagen, verborgen',
			'assistant.settings.errorUrlInvalid' => 'Vul een adres in dat begint met http:// of https://.',
			'assistant.settings.errorHeaderInvalid' => 'Deze headernaam of -waarde is niet geldig.',
			'assistant.settings.errorKeyRequired' => 'Vul de API-sleutel in.',
			'assistant.settings.errorUnauthorized' => 'De sleutel is geweigerd.',
			'assistant.settings.errorUnreachable' => 'Server niet bereikbaar. Controleer het adres en, bij https, het certificaat.',
			'assistant.settings.errorTimeout' => 'De server antwoordde niet op tijd.',
			'assistant.settings.errorToolsUnsupported' => 'Dit model kan geen tools gebruiken.',
			'assistant.settings.errorBadResponse' => 'Onverwacht antwoord van de server. Controleer het adres.',
			'assistant.settings.refreshModels' => 'Vernieuwen',
			'assistant.settings.showMore' => ({required Object count}) => 'Meer tonen (${count})',
			'assistant.settings.updatedToday' => 'Vandaag bijgewerkt',
			'assistant.settings.updatedDays' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: 'Gisteren bijgewerkt', other: '${n} dagen geleden bijgewerkt', ), 
			'assistant.settings.updatedMonths' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: 'Een maand geleden bijgewerkt', other: '${n} maanden geleden bijgewerkt', ), 
			'assistant.settings.updatedYears' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: 'Een jaar geleden bijgewerkt', other: '${n} jaar geleden bijgewerkt', ), 
			'assistant.settings.contextLength' => ({required Object size}) => '${size} context',
			'assistant.settings.priceFree' => 'Gratis',
			'assistant.settings.priceLow' => 'Goedkoop',
			'assistant.settings.priceMedium' => 'Gemiddelde prijs',
			'assistant.settings.priceHigh' => 'Duur',
			'assistant.settings.savedModelGone' => ({required Object model}) => '${model} wordt niet meer aangeboden. Kies hieronder een ander model.',
			'assistant.settings.updateModel' => 'Model bijwerken',
			'assistant.settings.updating' => ({required Object status}) => 'Bijwerken: ${status}',
			'assistant.settings.updateDone' => ({required Object model}) => '${model} is bijgewerkt',
			'assistant.settings.pullErrorUnknown' => 'Ollama heeft dit model niet meer in de bibliotheek. Kies een ander model.',
			'assistant.settings.pullErrorDisk' => 'Te weinig schijfruimte op de server om het model bij te werken.',
			'assistant.settings.pullErrorFailed' => ({required Object reason}) => 'Model bijwerken mislukt: ${reason}',
			'assistant.settings.webSearch' => 'Zoeken op internet',
			'assistant.settings.ollamaWebKey' => 'ollama.com-sleutel voor zoeken op internet (optioneel)',
			'assistant.settings.ollamaWebKeyHelp' => 'Zonder deze sleutel zoekt Big P alleen op Wikipedia.',
			'assistant.settings.webSearchNoteServer' => 'Staat standaard uit, zodat alles in je eigen netwerk blijft. Zet je hem aan, dan gaat de omschrijving van een titel die je zoekt naar Wikipedia en, met een ollama.com-sleutel, naar de zoekdienst van Ollama.',
			'assistant.settings.webSearchNoteCloud' => 'De omschrijving van een titel die je zoekt gaat naar Wikipedia en de zoekdienst van Ollama.',
			'assistant.settings.webSearchNoteOpenRouter' => 'De omschrijving van een titel die je zoekt gaat naar Wikipedia en de zoekfunctie van OpenRouter. Die kost ongeveer 0,005 tot 0,007 dollar per zoekopdracht.',
			'assistant.settings.voice' => 'Stem van Big P',
			'assistant.settings.voiceNote' => 'Korte gesproken reacties. Nooit tijdens dicteren of kijken.',
			'assistant.settings.factsOnline' => 'Online informatie aanvullen',
			'assistant.settings.factsOnlineNote' => 'Big P vult dan leeftijdsclassificatie, genres, speelduur, cast, score en streamingdiensten van een titel aan via TMDB, Trakt, TVmaze en Wikidata. Daarvoor gaan alleen de titel of de id\'s van die titel naar die diensten, nooit je account of profiel. Staat de schakelaar uit, dan gebruikt Big P alleen je server en Seerr.',
			'assistant.settings.tmdbKey' => 'Eigen TMDB-sleutel',
			'assistant.settings.tmdbKeyHelp' => 'Gratis aan te vragen op themoviedb.org (Instellingen > API). Plak de \'API Read Access Token\'. Seerr heeft zijn eigen TMDB, dus zonder sleutel werkt Big P ook, met minder details.',
			'assistant.settings.tmdbKeyStored' => 'Sleutel opgeslagen',
			'assistant.settings.tmdbKeySave' => 'Sleutel opslaan',
			'assistant.settings.tmdbKeyClear' => 'Sleutel wissen',
			'assistant.settings.kidsAges' => 'Leeftijden kinderen (dit profiel)',
			'assistant.settings.kidsAgesNone' => 'Niet ingesteld',
			'assistant.settings.kidsAgesClear' => 'Leeftijden wissen',
			'assistant.settings.kidsAgesValue' => ({required Object ages}) => '${ages} jaar',
			'assistant.settings.kidsProfile' => 'Kinderprofiel',
			'assistant.settings.kidsProfileNote' => 'Big P toont alleen titels die bij de leeftijd van de kinderen passen. Alleen voor dit profiel, alleen op dit toestel.',
			'assistant.settings.kidsProfileLocked' => 'Plex markeert dit account als beperkt, dus dit staat altijd aan.',
			'assistant.settings.kidsProfileNoPin' => 'Geen profiel op dit toestel heeft een pincode, dus iedereen kan dit uitzetten.',
			'assistant.settings.kidsProfilePinTitle' => 'Uitzetten met de pincode van',
			'assistant.tasks.working' => ({required Object count, required Object done}) => 'Bezig met ${count} taken · ${done} klaar',
			'assistant.tasks.allDone' => ({required Object count}) => '${count} taken zijn klaar.',
			'assistant.tasks.someDone' => ({required Object done, required Object count}) => '${done} van ${count} taken klaar.',
			'assistant.tasks.queued' => 'In de wachtrij',
			'assistant.tasks.running' => 'Bezig',
			'assistant.tasks.waiting' => 'Wacht op bevestiging',
			'assistant.tasks.completed' => 'Klaar',
			'assistant.tasks.failed' => 'Mislukt',
			'assistant.tasks.cancelled' => 'Geannuleerd',
			'assistant.tasks.found' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('nl'))(n, one: '1 titel gevonden', other: '${n} titels gevonden', ), 
			'assistant.tasks.choose' => 'Kies wat je wilt aanvragen',
			'assistant.tasks.cancelAll' => 'Alles annuleren',
			'assistant.tasks.numbered' => ({required Object n}) => 'Taak ${n}',
			'assistant.tasks.cancelTask' => ({required Object title}) => 'Annuleren: ${title}',
			'assistant.youAsked' => 'Je vroeg:',
			'assistant.option.notRequested' => 'Aan te vragen',
			'assistant.displays.missing' => ({required Object count, required Object server, required Object other}) => '${count} titels op ${server} ontbreken op ${other}',
			'assistant.displays.plays' => ({required Object count}) => '${count}× bekeken',
			'assistant.displays.noSource' => ({required Object server}) => 'Geen kijkgegevens beschikbaar voor ${server}.',
			'assistant.displays.playsShort' => ({required Object count}) => '${count}×',
			'assistant.displays.watchNow' => 'Op dit moment',
			'assistant.displays.watchDays' => ({required Object n}) => 'Afgelopen ${n} dagen',
			'assistant.displays.nobodyNow' => 'Er kijkt nu niemand.',
			'assistant.displays.noMoviesNow' => 'Er wordt nu geen film gekeken.',
			'assistant.displays.noShowsNow' => 'Er wordt nu geen serie gekeken.',
			'assistant.displays.kindUnknownNow' => ({required Object count}) => '${count} streams spelen af waarvan deze server het type niet zegt.',
			'assistant.displays.otherKindNow' => ({required Object count}) => '${count} andere streams spelen nu.',
			'assistant.displays.watchNowMovies' => 'Films op dit moment',
			'assistant.displays.watchNowShows' => 'Series op dit moment',
			'assistant.displays.nothingWatched' => 'In deze periode is niets bekeken.',
			'assistant.displays.partialData' => 'Niet elke server kon op tijd gelezen worden; dit kan onvolledig zijn.',
			'assistant.displays.watchTitle' => 'Kijkcijfers',
			'assistant.displays.playsTotal' => 'keer gekeken',
			'assistant.clarify.question' => 'Bedoel je alleen wat jij hebt gekeken, wat de anderen keken, of wat iedereen keek?',
			'assistant.clarify.questionHousehold' => 'Bedoel je wat de anderen keken, of wat iedereen keek?',
			'assistant.clarify.me' => ({required Object scope}) => 'Wat heb ik${scope} gekeken?',
			'assistant.clarify.meKind' => ({required Object kind, required Object scope}) => 'Welke ${kind} heb ik${scope} gekeken?',
			'assistant.clarify.others' => ({required Object scope}) => 'Wat keken de anderen${scope}?',
			'assistant.clarify.othersKind' => ({required Object kind, required Object scope}) => 'Welke ${kind} keken de anderen${scope}?',
			'assistant.clarify.everyone' => ({required Object scope}) => 'Wat keek iedereen${scope}?',
			'assistant.clarify.everyoneKind' => ({required Object kind, required Object scope}) => 'Welke ${kind} keek iedereen${scope}?',
			'assistant.clarify.today' => ' vandaag',
			'assistant.clarify.week' => ' deze week',
			'assistant.clarify.month' => ' deze maand',
			'assistant.clarify.days' => ({required Object n}) => ' in de laatste ${n} dagen',
			'assistant.clarify.movies' => 'films',
			'assistant.clarify.shows' => 'series',
			'assistant.followUp.watchNow' => 'Wie kijkt er nu?',
			'assistant.followUp.watchMonth' => 'Wie keek het meest de afgelopen 30 dagen?',
			'assistant.followUp.watchWeek' => 'Wie heeft deze week het meest gekeken?',
			'assistant.followUp.watchToday' => 'Wie keek er vandaag?',
			'assistant.followUp.watchYesterday' => 'Wie keek er gisteren?',
			'assistant.followUp.tonight.0' => 'Kies een komedie uit mijn bibliotheek voor vanavond.',
			'assistant.followUp.tonight.1' => 'Zoek een spannende film in mijn bibliotheek voor vanavond.',
			'assistant.followUp.tonight.2' => 'Heb ik iets voor de kinderen?',
			'assistant.followUp.tonight.3' => 'Welke serie in mijn bibliotheek kan ik vanavond beginnen?',
			'assistant.followUp.recent.0' => 'Wat is er onlangs aan mijn bibliotheek toegevoegd?',
			'assistant.followUp.recent.1' => 'Welke series zijn onlangs toegevoegd?',
			'assistant.followUp.recent.2' => 'Wat is er deze week toegevoegd?',
			'assistant.followUp.unwatched.0' => 'Welke films heb ik nog niet gezien?',
			'assistant.followUp.unwatched.1' => 'Welke films staan al lang ongezien in mijn bibliotheek?',
			'assistant.followUp.popular.0' => 'Welke populaire films heb ik nog niet?',
			'assistant.followUp.popular.1' => 'Welke nieuwe films zijn populair die ik nog niet heb?',
			'assistant.followUp.missingMovies' => 'Welke films ontbreken tussen mijn servers?',
			'assistant.followUp.missingShows' => 'Welke series ontbreken tussen mijn servers?',
			'assistant.followUp.jobs' => 'Welke taken lopen er nu op mijn servers?',
			'assistant.followUp.failedJobs' => 'Zijn er vandaag taken mislukt?',
			'assistant.match.inLibrary' => ({required Object servers}) => 'In je bibliotheek · ${servers}',
			'assistant.match.maybe' => 'mogelijk',
			'assistant.match.movie' => 'Film',
			'assistant.match.show' => 'Serie',
			'assistant.match.episode' => 'Aflevering',
			'assistant.match.episodeCode' => ({required Object season, required Object episode}) => 'S${season} A${episode}',
			'assistant.match.watchOn' => ({required Object services}) => 'Te zien op: ${services}',
			'assistant.match.more' => ({required Object count}) => '+${count}',
			'assistant.match.allAges' => 'AL',
			'assistant.match.score' => ({required Object score}) => 'Score ${score}',
			'playbackHandoff.button' => 'Pleya Fly',
			'playbackHandoff.description' => 'Verder kijken op een ander apparaat',
			'playbackHandoff.title' => 'Pleya Fly',
			'playbackHandoff.resumeFrom' => ({required Object title, required Object time}) => '${title} · verder vanaf ${time}',
			'playbackHandoff.thisIphone' => 'Deze iPhone',
			'playbackHandoff.thisIpad' => 'Deze iPad',
			'playbackHandoff.playingHere' => 'Speelt nu',
			'playbackHandoff.playingUntil' => 'Speelt hier tot de Apple TV begint',
			'playbackHandoff.tvReady' => 'Apple TV · Pleya open',
			'playbackHandoff.starting' => 'Starten op de Apple TV…',
			'playbackHandoff.switching' => ({required Object profile}) => 'De Apple TV wisselt naar profiel ${profile}…',
			'playbackHandoff.switchingPin' => ({required Object profile}) => 'Voer op de Apple TV de pincode van ${profile} in',
			'playbackHandoff.pinNotEntered' => 'Pincode niet ingevoerd op de Apple TV. Het blijft hier spelen.',
			'playbackHandoff.wrongProfile' => 'Gebruikt een ander profiel. Kies op de Apple TV jouw profiel en probeer het opnieuw.',
			'playbackHandoff.footer' => 'Geen AirPlay: Pleya op de Apple TV speelt zelf verder. Staat hij er niet bij? Open Pleya op de Apple TV.',
			'playbackHandoff.noneFoundTitle' => 'Geen Apple TV gevonden',
			'playbackHandoff.noneFound' => 'Een Apple TV kan Pleya niet zelf openen. Open Pleya op je Apple TV en zorg dat beide op hetzelfde wifi-netwerk zitten.',
			'playbackHandoff.searchAgain' => 'Opnieuw zoeken',
			'playbackHandoff.failedTitle' => ({required Object name}) => '${name} startte niet',
			'playbackHandoff.failedBody' => 'Je kijkt hier verder',
			'playbackHandoff.playingOn' => ({required Object name}) => 'Speelt nu op ${name}',
			'playbackHandoff.playingOnBody' => 'Verder met de afstandsbediening van je Apple TV',
			'playbackHandoff.received' => ({required Object from}) => 'Overgedragen vanaf ${from}',
			'playbackHandoff.receivedBody' => ({required Object title, required Object time}) => '${title} · verder vanaf ${time}',
			'playbackHandoff.continueOn' => 'Verder kijken op',
			'playbackHandoff.phoneReady' => 'Pleya open',
			'playbackHandoff.searchingPhones' => 'Zoeken naar iPhone en iPad…',
			'playbackHandoff.startingOn' => ({required Object name}) => 'Starten op ${name}…',
			'playbackHandoff.switchingOn' => ({required Object name, required Object profile}) => '${name} wisselt naar profiel ${profile}…',
			'playbackHandoff.switchingPinOn' => ({required Object name}) => 'Voer op ${name} de pincode in',
			'playbackHandoff.wrongProfileOn' => ({required Object name}) => 'Gebruikt een ander profiel. Kies op ${name} jouw profiel en probeer het opnieuw.',
			'playbackHandoff.pinNotEnteredOn' => ({required Object name}) => 'Pincode niet ingevoerd op ${name}. Het blijft hier spelen.',
			'playbackHandoff.noPhoneTitle' => 'Geen iPhone of iPad gevonden',
			'playbackHandoff.noPhone' => 'Een Apple TV kan Pleya op je iPhone niet zelf openen. Open Pleya op je iPhone of iPad op hetzelfde wifi-netwerk.',
			'playbackHandoff.noPhoneHostDown' => 'Deze Apple TV is nu niet vindbaar in je netwerk. Controleer of Companion-afstandsbediening aan staat in Instellingen en of je server verbonden is, en zoek over een minuut opnieuw.',
			'playbackHandoff.resumeAt' => ({required Object time}) => 'Verder vanaf ${time}',
			'playbackHandoff.playingOnPhoneBody' => 'Kijk verder op je iPhone of iPad',
			'flyFollow.playingOn' => ({required Object name}) => 'Speelt op ${name}',
			'flyFollow.at' => ({required Object time}) => 'bij ${time}',
			'flyFollow.take' => 'Meenemen',
			'flyFollow.unsupported' => 'Meenemen kan niet: een lokale map, Pleya Share of live tv',
			'flyFollow.busy' => ({required Object name}) => 'Samen kijken loopt al op ${name}',
			'flyFollow.busyHere' => 'Samen kijken loopt al',
			'flyFollow.unreachable' => 'Dit profiel kan de server van deze titel niet bereiken',
			'flyFollow.failedTitle' => 'Meenemen lukte niet',
			'flyFollow.failedBody' => ({required Object name}) => '${name} speelt gewoon door',
			'flyFollow.syncedWith' => ({required Object name}) => 'Synchroon met ${name}',
			'flyFollow.soundOn' => 'Geluid aan',
			'flyFollow.tvStopped' => ({required Object name}) => '${name} is gestopt',
			'flyFollow.tvStoppedBody' => 'Meekijken is gestopt',
			'flyFollow.watchingAlong' => ({required Object name}) => '${name} kijkt mee',
			'flyFollow.watchingAlongBody' => 'Synchroon · pauzeren en spoelen gelden voor beide',
			'flyFollow.received' => ({required Object from}) => 'Meekijken met ${from}',
			'flyFollow.deviceReady' => ({required Object name}) => '${name} · Pleya open',
			'flyFollow.move' => 'Verplaatsen',
			'flyFollow.moveSubtitle' => ({required Object device}) => 'Verder op de ${device}, de Apple TV stopt',
			'flyFollow.followSubtitle' => ({required Object device}) => 'De Apple TV speelt door, de ${device} kijkt synchroon mee',
			'flyFollow.followingOn' => ({required Object name}) => 'Meenemen naar ${name}…',
			'flyFollow.side' => ({required Object device}) => 'Meenemen start op de ${device} zonder geluid. Pauzeren en spoelen werkt op beide schermen. Gaat de ${device} op slot of sluit je hem, dan speelt de Apple TV door.',
			'flyFollow.busyPhone' => 'Samen kijken loopt al op deze telefoon',
			'localLibrary.playbackUnavailable' => 'Maak verbinding met de server of download deze video om af te spelen.',
			'localLibrary.title' => 'Lokale bibliotheek',
			'localLibrary.enable' => 'Offline index inschakelen',
			'localLibrary.description' => 'Bewaar metadata en posters van al je bibliotheken op dit apparaat. De eerste download kan lang duren en veel opslag gebruiken. Video’s worden niet gedownload.',
			'localLibrary.wifiOnly' => 'Alleen via wifi synchroniseren',
			'localLibrary.wifiDescription' => 'Pauzeer vooraf ophalen via mobiele data. Zet uit om ook mobiele data toe te staan.',
			'localLibrary.status' => 'Status',
			'localLibrary.disabled' => 'Vooraf ophalen staat uit. Eerder opgeslagen inhoud blijft beschikbaar.',
			'localLibrary.syncing' => 'Metadata en posters ophalen…',
			'localLibrary.ready' => 'Lokale bibliotheek is bijgewerkt',
			'localLibrary.wifi' => 'Wachten op wifi',
			'localLibrary.offline' => 'Offline · opgeslagen inhoud wordt getoond',
			'localLibrary.storage' => 'Gepauzeerd · onvoldoende vrije opslag. Er is niets gewist.',
			'localLibrary.storageUnavailable' => 'Gepauzeerd · vrije opslag kon niet worden gecontroleerd',
			'localLibrary.paused' => 'Gepauzeerd · hervat zodra Pleya actief is',
			'localLibrary.error' => 'Bijwerken onvolledig · eerder opgeslagen inhoud is behouden',
			'localLibrary.progress' => ({required Object count}) => '${count} items verwerkt',
			'localLibrary.usage' => 'Gebruik van opslagruimte',
			'localLibrary.lastSync' => 'Laatste synchronisatie',
			'localLibrary.never' => 'Nog niet voltooid',
			'localLibrary.syncNow' => 'Nu synchroniseren',
			'localLibrary.clear' => 'Lokale gegevens wissen',
			'localLibrary.clearMessage' => 'De lokaal opgeslagen bibliotheekmetadata en posters van dit profiel wissen? Inhoud op de server en gedownloade video’s blijven behouden.',
			'localLibrary.afterClear' => 'Lokale bibliotheek gewist',
			'localLibrary.chooseAfterClear' => 'Vooraf ophalen uitzetten of je bibliotheek opnieuw ophalen? Je netwerkvoorkeur blijft gelden.',
			'localLibrary.keepOff' => 'Vooraf ophalen uitzetten',
			'localLibrary.refill' => 'Bibliotheek opnieuw ophalen',
			'settingsStudio.forYou' => 'Voor jou',
			'settingsStudio.connectionsAndProfiles' => 'Verbindingen en profielen',
			'settingsStudio.system' => 'Systeem',
			'settingsStudio.integrations' => 'Koppelingen',
			'settingsStudio.libraryAndHome' => 'Bibliotheek & Home',
			'settingsStudio.personal' => 'Persoonlijk',
			'settingsStudio.mainTagline' => 'Maak Pleya helemaal van jou.',
			'settingsStudio.tvTagline' => 'Jouw kijkervaring, tot in detail.',
			'settingsStudio.appearanceHeadline' => 'Zo ziet jouw Pleya eruit',
			'settingsStudio.livePreview' => 'Live voorbeeld',
			'settingsStudio.yourLibrary' => 'Jouw bibliotheek',
			'settingsStudio.viewPreview' => 'Bekijk voorbeeld',
			'settingsStudio.playbackExperience' => 'Afspeelervaring',
			'settingsStudio.yourWatchlist' => 'Je kijklijst',
			'settingsStudio.yourContent' => 'Jouw content',
			'settingsStudio.lightMode' => 'Lichte modus',
			'settingsStudio.darkMode' => 'Donkere modus',
			'settingsStudio.oledMode' => 'OLED-modus',
			_ => null,
		} ?? switch (path) {
			'settingsStudio.systemMode' => 'Systeemmodus',
			'settingsStudio.posterView' => 'Posterweergave',
			'settingsStudio.listView' => 'Lijstweergave',
			'settingsStudio.libraries' => 'Bibliotheken',
			'settingsStudio.serversAndSources' => 'Servers en bronnen',
			'settingsStudio.contentAndWindow' => 'Inhoud en venster',
			'settingsStudio.quality' => 'Kwaliteit',
			'settingsStudio.maintenance' => 'Onderhoud',
			'settingsStudio.densityValue' => ({required Object value}) => '${value} van 5',
			'settingsStudio.existingSources' => 'Bestaande bronnen',
			'settingsStudio.preferredAudio' => 'Voorkeurstaal audio',
			'settingsStudio.preferredSubtitles' => 'Voorkeurstaal ondertitels',
			'settingsStudio.subtitleWhen' => 'Ondertitels altijd / vreemde taal / nooit',
			'settingsStudio.reorderRows' => 'Rijen in volgorde slepen',
			'settingsStudio.rowVisibility' => 'Rij zichtbaar of verborgen',
			'settingsStudio.addOwnRow' => 'Eigen rij toevoegen',
			'settingsStudio.removeOwnRow' => 'Eigen rij verwijderen',
			'settingsStudio.chooseRowToRemove' => 'Welke rij?',
			'settingsStudio.hiddenContinueWatching' => 'Verborgen Verder kijken beheren',
			'settingsStudio.storage' => 'Opslag',
			'settingsStudio.managePlex' => 'Plex-servers beheren',
			'settingsStudio.manageJellyfin' => 'Jellyfin-bronnen beheren',
			'settingsStudio.manageEmby' => 'Emby-bronnen beheren',
			'settingsStudio.managePleyaServer' => 'Pleya Server-bronnen beheren',
			'settingsStudio.removeSource' => 'Bron ontkoppelen / verwijderen',
			'settingsStudio.linkPlex' => 'Plex-account koppelen',
			'settingsStudio.addJellyfin' => 'Jellyfin toevoegen',
			'settingsStudio.addEmby' => 'Emby toevoegen',
			'settingsStudio.addPleyaServer' => 'Pleya Server toevoegen',
			'settingsStudio.tvFooterHint' => 'Menu: terug · Selecteer: openen of schakelen',
			'settingsStudio.video' => 'Video',
			'settingsStudio.controls' => 'Besturing',
			'settingsStudio.diagnostics' => 'Diagnose',
			'settingsStudio.activeProfile' => 'Actief profiel',
			'seerrIssues.title' => 'Meldingen',
			'seerrIssues.subtitle' => 'Gemelde problemen met films en series',
			'seerrIssues.open' => 'Open',
			'seerrIssues.resolved' => 'Opgelost',
			'seerrIssues.mine' => 'Mijn meldingen',
			'seerrIssues.empty' => 'Geen meldingen in dit overzicht.',
			'seerrIssues.loadMore' => 'Meer laden',
			'seerrIssues.video' => 'Beeld',
			'seerrIssues.audio' => 'Geluid',
			'seerrIssues.subtitles' => 'Ondertiteling',
			'seerrIssues.other' => 'Overig',
			'seerrIssues.seasonNumber' => ({required Object number}) => 'Seizoen ${number}',
			'seerrIssues.episodeNumber' => ({required Object number}) => 'Aflevering ${number}',
			'seerrIssues.number' => ({required Object number}) => 'Melding #${number}',
			'seerrIssues.unknownAuthor' => 'Onbekende gebruiker',
			'seerrIssues.reply' => 'Schrijf een reactie',
			'seerrIssues.sendReply' => 'Reactie plaatsen',
			'seerrIssues.resolve' => 'Markeren als opgelost',
			'seerrIssues.reopen' => 'Melding heropenen',
			'seerrIssues.unavailable' => 'Meldingen zijn niet beschikbaar voor dit account.',
			'seerrIssues.serverUnsupported' => 'Deze server ondersteunt geen meldingen.',
			'seerrIssues.loadFailed' => 'Meldingen ophalen uit Seerr is mislukt.',
			'seerrIssues.changeUnconfirmed' => 'Seerr heeft je wijziging niet bevestigd. Controleer het gesprek voordat je het opnieuw probeert.',
			'seerrIssues.quickReplies' => 'Snel antwoorden',
			'seerrIssues.quickLooking' => 'Ik kijk ernaar',
			'seerrIssues.quickNewVersion' => 'Ik heb een nieuwe versie gevraagd',
			'seerrIssues.quickFixed' => 'Opgelost, probeer het opnieuw',
			'seerrIssues.tileOpen' => 'open',
			'seerrIssues.tileResolved' => 'opgelost',
			'pleyaNotifications.pushTitle' => 'Push op dit toestel',
			'pleyaNotifications.pushExplanation' => 'Ontvang nieuwe aanwinsten van je eigen Pleya Server, ook als Pleya gesloten is. iOS vraagt toestemming zodra je een categorie aanzet.',
			'pleyaNotifications.pushOneAccount' => ({required Object name}) => 'Op dit toestel gaat push van deze server naar één account. Nu is dat ${name}; aanzetten hier zet het daar uit.',
			'pleyaNotifications.pushOffline' => 'Wijzigingen gaan in zodra dit toestel de server weer kan bereiken.',
			'pleyaNotifications.pushPending' => 'De pushvoorkeuren konden niet worden bevestigd. Controleer de toestemming in iOS en probeer opnieuw.',
			'pleyaNotifications.title' => 'Notificaties',
			'pleyaNotifications.subtitle' => 'Kies welke updates je ontvangt',
			'pleyaNotifications.settings' => 'Notificatievoorkeuren',
			'pleyaNotifications.enable' => 'Notificaties in Pleya inschakelen',
			'pleyaNotifications.explanation' => 'Kies welke updates je in Pleya wilt zien. Alle categorieën staan standaard uit.',
			'pleyaNotifications.disabled' => 'Notificaties staan uit. Kies in de voorkeuren welke updates je wilt ontvangen.',
			'pleyaNotifications.empty' => 'Geen nieuwe updates.',
			'pleyaNotifications.requests' => 'Updates over mijn aanvragen',
			'pleyaNotifications.reports' => 'Updates over mijn meldingen',
			'pleyaNotifications.movies' => 'Nieuwe films in mijn bibliotheken',
			'pleyaNotifications.episodes' => 'Nieuwe afleveringen in mijn bibliotheken',
			'pleyaNotifications.releases' => 'Releasedatums van gevolgde films en series',
			'pleyaNotifications.app' => 'Nieuwe Pleya-versies',
			'pleyaNotifications.manageRequests' => 'Nieuwe aanvragen om te beoordelen',
			'pleyaNotifications.manageRequestsTitle' => 'Aanvragen beheren',
			'pleyaNotifications.manageReports' => 'Nieuwe gebruikersmeldingen',
			'pleyaNotifications.version' => ({required Object version}) => 'Pleya ${version} is beschikbaar',
			'pleyaNotifications.loadPartial' => 'Sommige updates konden niet worden geladen.',
			'pleyaNotifications.saveFailed' => 'Je voorkeuren konden niet worden opgeslagen.',
			_ => null,
		};
	}
}
