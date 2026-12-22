# Frametijdlog op alle platforms

Roadmap: A-06 / A-17 (meetgereedschap voor de zwaarte bij scrollen en navigeren).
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

Afwijking van het plan: geen nieuwe schakelaar. De bestaande instelling Debuglogging doet dit al,
dus er is geen nieuw scherm, geen vertaling en geen Verify-scenario nodig.

## Bewijs

- `flutter test test/services/frame_timing_log_test.dart`: 12 geslaagd (5 nieuw).
- Negatieve controle: met de oude tv-voorwaarde terug falen de twee tests voor niet-tv.
- `scripts/ci_checks.sh`: SDK-pin, format, codegen en analyzer groen. De sectie native format faalt
  in deze cloudomgeving omdat `swift-format` ontbreekt; deze wijziging raakt geen native code.
- Niet op een toestel gedraaid. Of elk platform zijn verversingssnelheid goed meldt, blijkt pas uit
  de eerste `budget=` in een echt log.

## Zo meet je

1. Zet Instellingen > Debuglogging aan en herstart de app.
2. Doe elk ongeveer tien seconden: Home verticaal, één rij horizontaal, Alle films van boven naar
   beneden, wisselen tussen hoofdtabs, een detailpagina openen en sluiten. Loop daarna de plekken na
   die het zwaarst voelen.
3. Exporteer het log en zoek op `FrameTiming:`.

Lezen: `build` hoog wijst op widgetwerk (kijk naar `cards=`), `raster` hoog op tekenwerk (blur,
glas, grote afbeeldingen), een oplopende `rss` op afbeeldingen in het geheugen.

## Open

De meting zelf, per platform, en daarna de fixes per oorzaak.
