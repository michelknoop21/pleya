# Frametijdlog op alle platforms

Roadmap: A-06 / A-17 (meetgereedschap voor de zwaarte bij scrollen en navigeren). Die koppeling
is los: geen van beide noemt prestaties, en Android en Apple TV vallen er maar deels onder. De fixes
die uit de meting volgen hebben een eigen ID of een vastgelegde afwijking nodig; dat is aan Michel.
Unified impact: geen bronpad; alleen diagnostiek.

## Melding

De app voelt zwaar bij scrollen en navigeren, op Apple TV, iPhone/iPad, Mac en Android (Michel,
22 december 2026). Er is geen meting die zegt waar dat zit.

## Wijziging

`lib/services/frame_timing_log.dart` schreef alleen op tv. Nu schrijft hij op elk platform, onder
dezelfde voorwaarde als voorheen: **Debuglogging** moet aan staan (de regel gaat via `appLogger.d`).

- Buiten tv volgt het framebudget het scherm: 8,3 ms op 120 Hz, 16,7 ms op 60 Hz. Op tv blijft het
  16,7 ms, zodat nieuwe metingen vergelijkbaar blijven met de oude.
- Elke regel noemt nu `budget=`, zodat te zien is waartegen `missed` geteld is.
- Met debuglogging uit bouwt de callback geen regel; hij zet alleen de twee tellers op nul, zodat de
  eerste regel na het aanzetten één batch dekt en niet de hele sessie.

Afwijking van het plan: geen nieuwe schakelaar. De bestaande instelling Debuglogging doet dit al,
dus er is geen nieuw scherm, geen vertaling en geen Verify-scenario nodig.

## Bewijs

- `flutter test test/services/frame_timing_log_test.dart`: 14 geslaagd (7 nieuw).
- Negatieve controles: met de tv-voorwaarde terug in de callback faalt de test dat een batch buiten
  tv het log haalt; zonder het nullen van de tellers op het uit-pad faalt de test voor debuglogging uit.
- `scripts/ci_checks.sh`: SDK-pin, format, codegen en analyzer groen. De sectie native format faalt
  in deze cloudomgeving omdat `swift-format` ontbreekt; deze wijziging raakt geen native code.
- De twee tests voor de `cards=`-teller (`media_card_full_card_test.dart`,
  `mobile_media_card_test.dart`) zijn na de reviewronde niet lokaal gedraaid; in die sessie was geen
  Flutter beschikbaar. CI draait ze.
- Niet op een toestel gedraaid. Of elk platform zijn verversingssnelheid goed meldt, blijkt pas uit
  de eerste `budget=` in een echt log.

## Zo meet je

1. Zet Instellingen > Debuglogging aan en herstart de app.
2. Doe elk ongeveer tien seconden: Home verticaal, één rij horizontaal, Alle films van boven naar
   beneden, wisselen tussen hoofdtabs, een detailpagina openen en sluiten. Loop daarna de plekken na
   die het zwaarst voelen.
3. Exporteer het log en zoek op `FrameTiming:`.

Lezen: `build` hoog wijst op widgetwerk (kijk naar `cards=`), `raster` hoog op tekenwerk (blur, glas, grote
afbeeldingen), een oplopende `rss` op afbeeldingen in het geheugen.

Valkuilen:
- `cards=` telt de tv-kaart, de gewone `MediaCard` en de `MobileMediaCard` van Home en de catalogus
  op de telefoon (toegevoegd na de eerste versie van dit rapport). Andere kaarten tellen niet mee,
  onder meer afleveringskaarten, de Seerr-kaarten en de hero op de telefoon, en op tv de kaarten van
  zoeken, de kijklijst, collecties en personen.
- `missed32` telt frames boven twee keer het budget: 33,3 ms bij 60 Hz, maar 16,7 ms bij 120 Hz.
- Het budget volgt de snelheid die het scherm meldt. Rendert een toestel lager dan het meldt
  (energiebesparing, variabele snelheid), dan telt bijna elk frame als gemist. Kijk dan naar
  `pacing=`.

## Open

De meting zelf, per platform, en daarna de fixes per oorzaak.
