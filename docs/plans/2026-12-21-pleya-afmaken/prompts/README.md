# Prompts voor de lokale sessie

Per bundel één bestand met de prompt die Michel in een Claude Code-sessie op zijn Mac plakt. Wat
die sessie zelfstandig mag staat in het
[mandaatbesluit](../../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), punt 3. De sessie
schrijft haar bewijs naar `docs/qa/` op een eigen branch en opent een PR.

| Bundel | Prompt | Plakken als |
| --- | --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | [`bundel-1-g1-en-app-fixes.md`](bundel-1-g1-en-app-fixes.md) | Niet meer nodig: PR #745 is gemerged en de prompt is gebruikt op 22 en 23 december 2026; de testserver staat sindsdien op de versie van bundel 1, dus opnieuw plakken stopt daar. De uitrol op productie loopt verder via stap 1a van de prompt van bundel 2 |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | [`bundel-2-server-pariteit.md`](bundel-2-server-pariteit.md) | Niet meer nodig: bundel 2 staat sinds 26 december 2026 op de echte server ([verslag](../../../qa/2026-12-24-bundel-2.md)) |
| 3. Snellere meldingen van Pleya Server | [`bundel-3-snelle-meldingen.md`](bundel-3-snelle-meldingen.md) | Niet meer nodig: bundel 3 staat sinds 26 december 2026 op de testserver en de echte server ([verslag](../../../qa/2026-12-26-bundel-3.md)) |
| 2 en 3 zonder Michel | [`bundel-2-en-3-zonder-michel.md`](bundel-2-en-3-zonder-michel.md) | Niet meer nodig: beide bundels staan sinds 26 december 2026 op de echte server |
| Android, fase 4 | [`android-fase-4-zonder-michel.md`](android-fase-4-zonder-michel.md) | Kan starten. Stand op 25 december 2026: #817 tot en met #820 staan op `main`, en de prompt zelf kwam mee met #824. De sessie controleert dat zelf en stopt anders. Bouwt de Android-app met de bestaande sleutel, proeft hem op een emulator en zet hem klaar naast de huidige. Zet niet open en rolt de site niet uit |
| Volgende TestFlight-build | [`volgende-build-testflight.md`](volgende-build-testflight.md) | Kan na de merge van #903 en zodra #904 gemerged is (stand 28 december 2026); de sessie controleert #900, #901, #902 en #904 zelf. #899 gaat niet mee; de voorcontrole daarvoor is stap 6a. De eerste ronde stopte op 26 december 2026 zonder build, door fouten in de meting; die zijn hersteld en de drie proeven slaagden daarna op een nagebootste Apple TV bij GitHub. Eén build voor iPhone, iPad, Apple TV en Mac vanaf de kop van `main`, met alles van na build 473 tot het moment dat de sessie begint. De sessie draait eerst drie proeven op een nagebootste Apple TV en maakt geen build als de app daar faalt. Daarna uploaden, een tag op de broncode, testtips en een verslag. Hierop wachten de site, het openzetten van de nieuwe Android-versie en de toestelronde |
| Kijken op meer toestellen, op de server | [`server-afspeelsessie.md`](server-afspeelsessie.md) | Na de TestFlight-build, na de merge van #903. Zet wat sinds bundel 3 aan serverwerk op `main` kwam (#841, #878, #889, #897) op de testserver, met de ketencontroles en een proef in een echte browser. Naar de echte server alleen als Michel na de slotregel van de prompt zelf zijn ja typt, op de nachtelijke back-up met een hersteltest op de testserver. Geen migratie |
