# Prompts voor de lokale sessie

Per bundel één bestand met de prompt die Michel in een Claude Code-sessie op zijn Mac plakt. Wat
die sessie zelfstandig mag staat in het
[mandaatbesluit](../../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), punt 3. De sessie
schrijft haar bewijs naar `docs/qa/` op een eigen branch en opent een PR.

| Bundel | Prompt | Plakken als |
| --- | --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | [`bundel-1-g1-en-app-fixes.md`](bundel-1-g1-en-app-fixes.md) | Niet meer nodig: PR #745 is gemerged en de prompt is gebruikt op 22 en 23 december 2026; de testserver staat sindsdien op de versie van bundel 1, dus opnieuw plakken stopt daar. De uitrol op productie loopt verder via stap 1a van de prompt van bundel 2 |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | [`bundel-2-server-pariteit.md`](bundel-2-server-pariteit.md) | Kan starten. Stand op 24 december 2026: #777, #780, #782, #788 (`claude/server-gekeken-telling`) en #791 (`claude/server-mediabestanden`) zijn gemerged. Staat productie nog op de versie van vóór bundel 1, dan maakt de sessie eerst bundel 1 daar af |
| 3. Snellere meldingen van Pleya Server | [`bundel-3-snelle-meldingen.md`](bundel-3-snelle-meldingen.md) | bundel 2 op productie staat (schema 42); de sessie controleert dat zelf en stopt anders. Stand op 24 december 2026: #796 en #797 staan op `main` en zijn nergens uitgerold. Geen migratie en geen app-build |
| 2 en 3 zonder Michel | [`bundel-2-en-3-zonder-michel.md`](bundel-2-en-3-zonder-michel.md) | Michel er niet bij blijft. De sessie slaat over waar ze hem voor nodig heeft en rolt bundel 2 uit op productie, op de nachtelijke back-up van de server (geslaagd, hooguit 24 uur oud) met een hersteltest van een kopie op de testserver; zijn ja daarvoor is vooraf gegeven ([besluit](../../../DECISIONS.md#dec-xxx-altijd-testflight-en-ronde-zonder-michel)). Bundel 3 volgt in een tweede ronde met dezelfde prompt, na een nachtelijke back-up van na bundel 2. Zelf een back-up maken op productie kan de sessie niet. Geen private build en geen nieuwe TestFlight-build |
| Android, fase 4 | [`android-fase-4-zonder-michel.md`](android-fase-4-zonder-michel.md) | Kan starten. Stand op 25 december 2026: #817 tot en met #820 staan op `main`, en de prompt zelf kwam mee met #824. De sessie controleert dat zelf en stopt anders. Bouwt de Android-app met de bestaande sleutel, proeft hem op een emulator en zet hem klaar naast de huidige. Zet niet open en rolt de site niet uit |
