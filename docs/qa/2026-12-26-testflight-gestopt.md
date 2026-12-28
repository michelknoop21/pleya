# TestFlight-ronde 26 december 2026: gestopt

**Geen nieuwe build voor iPhone, iPad, Apple TV of Mac.** De ronde stopte bij stap 3, de verplichte profielproef op de tvOS-simulator. Build 473 blijft ongewijzigd. Geen upload, tag, nieuwe testtips of koppeling aan een App Store-versie uitgevoerd.

## Bron en voorbereiding

Vaste bron: `4b4e8be8a0438b1276a21e630969e1552b209d7b` (merge #877), van de GitHub-remote `main` bij aanvang. #814, #839, #845, #851 en #855 zijn gemergde voorouders. Alle drie push-controles op precies die SHA zijn geslaagd, zonder herkansing:

| Controle | Run | Uitkomst |
| --- | --- | --- |
| CI - Sanity Checks | [51987301953](https://github.com/michelknoop21/pleya/actions/runs/51987301953) | Groen |
| CI - Server en Web | [51987301984](https://github.com/michelknoop21/pleya/actions/runs/51987301984) | Groen |
| Pleya Verify | [51987301991](https://github.com/michelknoop21/pleya/actions/runs/51987301991) | Groen |

Bestaande schone release-worktree gebruikt. Voorgeschreven opruimscript geslaagd; 97 en 289 GiB vrij op de twee schijven. Vastgezette SDK en beide dependency-controles geslaagd. GitHub-toegang en drie vereiste Apple-waarden aanwezig; één geldig distributie- en twee geldige installercertificaten voor het team. Geen gevulde Trakt-waarde op de gecontroleerde plekken en geen afwijkende expliciete Big P-waarde. Doctor bevestigde `idb`.

## Simulatorproeven

- `tvos.profile.manage-gate`: validatie groen, run **FAILED** op de vaste SHA met schone werkmap. Duur 1.413.742 ms inclusief opbouw. 19 stappen geslaagd tot en met regel 29 van het scenario: de profielbeheerlijst opent en `profile.menu[1]` is aanwezig. Regel 30 faalt: `wait_until timed out after 5000ms: {focused: profile.tile[0], timeout: 5000}`. Het uiteindelijke UI-overzicht bevat dubbele ID's voor `profile.tile[0]` en `profile.tile[1]`. De eerste `profile.tile[0]` is niet gefocust; `profile.tile[0]#2` is wel gefocust en toont hetzelfde actieve testprofiel. De focustrace laat de overgang naar de profieltegel na het openen van beheer zien. Tijdens de mislukte wachtstap gingen de gebouwde frames van 199 naar 210 en gerenderde frames van 198 naar 210. Geen aangetoonde simulator- of netwerkstoring. De dubbele registratie verklaart waarom de verwachte selector niet gefocust wordt gevonden; niet vastgesteld of dit ook een zichtbare appfout is. Eerste geplande schermafbeelding op regel 32 niet bereikt; er waren geen beelden in de bundel. Pincodebeveiliging en verwijderen van het actieve profiel zijn daarom niet bewezen. Geen herkansing of script-/appwijziging: ook een scenario-afwijking bij deze eerste verplichte proef blokkeert de release.
- `tvos.playback.silent-server`: niet gestart door stopregel; open.
- `tvos.settings.add-pleya-server`: niet gestart door stopregel; open.

## Uitrol en open punten

| Platform | Upload | Verwerking | Testtips | App Store-koppeling |
| --- | --- | --- | --- | --- |
| iOS (iPhone/iPad) | Niet gestart | Niet van toepassing | Niet gezet | Niet gewijzigd |
| tvOS | Niet gestart | Niet van toepassing | Niet gezet | Niet gewijzigd |
| macOS | Niet gestart | Niet van toepassing | Niet gezet | Niet gewijzigd |

Trakt-releasebewijs per platform: niet gemeten, want stap 4 is niet gestart. Alleen de voorbereidende controles waren groen; geen release-log of AOT-log beschikbaar. Geen nieuw buildnummer of broncodetag. De release-worktree is schoon op de vastgelegde SHA. Geen wijzigingen in app, tests, scripts, `pubspec.yaml`, TestFlight, server, NAS, website of Android.

**De site: nee.** Nieuwe Android-versie wacht eveneens. Eerst de dubbele focusregistratie in het verplichte scenario onderzoeken en de volgende ronde volgens de normale releasepoorten uitvoeren. Voor Michel blijft de toestelronde open; geen nieuwe build om te installeren. De fysieke kijk-, speel-, inlog- en afstandsbedieningsproeven zijn niet uitgevoerd. Een simulator is geen bewijs van gedrag op echte Apple TV-hardware.

Roadmap: regie. Unified impact: geen; uitsluitend verslag.
