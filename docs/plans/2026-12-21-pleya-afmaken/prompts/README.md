# Prompts voor de lokale sessie

Per bundel één bestand met de prompt die Michel in een Claude Code-sessie op zijn Mac plakt. Wat
die sessie zelfstandig mag staat in het
[mandaatbesluit](../../../DECISIONS.md#dec-xxx-mandaat-zelfstandig-afronden), punt 3. De sessie
schrijft haar bewijs naar `docs/qa/` op een eigen branch en opent een PR.

| Bundel | Prompt | Plakken als |
| --- | --- | --- |
| 1. G1 en de app-fixes van 21 en 22 december | [`bundel-1-g1-en-app-fixes.md`](bundel-1-g1-en-app-fixes.md) | PR #745 gemerged is. Gebruikt op 22 en 23 december 2026; de testserver staat sindsdien op de versie van bundel 1, dus opnieuw plakken stopt daar. De uitrol op productie loopt verder via stap 1a van de prompt van bundel 2 |
| 2. Gegevens van Pleya Server in de app, en de ondertitelgrootte | [`bundel-2-server-pariteit.md`](bundel-2-server-pariteit.md) | PR #791 (`claude/server-mediabestanden`) gemerged is. Stand op 24 december 2026: PR #791 is nagekeken en wacht op groene controles en de merge; #777, #780, #782 en #788 (`claude/server-gekeken-telling`) zijn gemerged sinds 23 december 2026. Staat productie nog op de versie van vóór bundel 1, dan maakt de sessie eerst bundel 1 daar af |
