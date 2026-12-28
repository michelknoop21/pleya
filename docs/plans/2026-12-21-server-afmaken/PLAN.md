# Plan: Pleya Server afmaken, eerst wat half af is

> **Vervangen als werkvolgorde op 28 december 2026** door het [plan voor alles wat open staat](../2026-12-28-alles-open/PLAN.md), spoor 2.
> Dit plan blijft staan als verslag van de keuzes van 21 december.

Roadmap: C-05 (met A-21 voor push, BP-08b voor geheugensync). Geen nieuw werkpakket.

Goedgekeurd door Michel op 21 december 2026. Dit is de server/web-stroom uit het
[plan Pleya afmaken](../2026-12-21-pleya-afmaken/PLAN.md); de volgorde staat in
`docs/ROADMAP.md`, de status in `docs/PLEYA-SERVER-MASTERLIST.md`.

**Stand 21 december 2026, avond:** golf 0 is gemerged (#727, `89980939`). Uit golf 2 staan
S22.8 (#728, `2c157fe0`) en de S8-rest met de zijbalk (#729, `590bf60c`) gemerged; S4.3 bleek al gebouwd sinds
DEC-155, alleen het NAS-bewijs ontbreekt. Golf 1 is nog niet gedraaid.

## Context

Michel vroeg om een plan voor het afmaken van Pleya Server. Zijn keuzes (21 december 2026):

- **Eindpunt:** eerst de taken die in de masterlijst op `[~]` bezig staan afronden en bewijzen.
  Er start niets nieuws (boeken S3/S6/S9/S12, realtime S21, LAN first S27, PS-12 blijven dicht).
- **Verdeling:** cloudsessies bouwen tot een groene PR; een lokale sessie op de Mac doet NAS,
  toestellen en builds, met één prompt per golf.
- **Plex gaat niet uit.** Dat is een nieuw productbesluit en raakt S15.5, S15.9, P8 en PS-12.
- **Eerst de masterlijst rechtzetten.**

Wat het onderzoek liet zien (`docs/PLEYA-SERVER-MASTERLIST.md` op main `7739bb64`):

- De lijst loopt achter. Verwijderen (#699, #702), startpositie (#703), de drie servergaten
  (`725d2dfe`) en de inlog-fix (#723, #724) staan op main, maar de regels zeggen "lokaal, niet
  gecommit" of "niet gemerged". De teller (166 taken, 92 gereed, 39 bezig, 35 open) is van 5 november.
- Van de ruim 50 `[~]`-regels wacht het grootste deel niet op code maar op bewijs: de NAS of
  testinstance, een echt toestel, of de browser tegen een echte server.
- Een kleiner deel heeft echt bouwwerk over (zie golf 2).

## Golf 0: register en besluit (cloud, alleen documentatie)

Eén PR die alleen docs raakt, met onafhankelijke review (authority-bestanden).

1. **Reconciliatie.** Elke `[~]`- en `[!]`-regel vergelijken met main: staat de code erop, dan
   commit of PR als bewijs in de regel en de "Open:"-rest letterlijk behouden. Niets gaat naar `[x]`
   zonder het bewijs dat de regel zelf eist. Tellers opnieuw meten met
   `scripts/masterlist_counts.sh --check`; `docs/ROADMAP.md` C-05-status meenemen.
2. **Restlijst per regel.** Een nieuw bestand `docs/qa/2026-12-21-server-restlijst.md`: per
   `[~]`-regel één zin wat er nog ontbreekt, ingedeeld als code, NAS, toestel, browser of besluit.
   Dit is de werklijst voor golf 1 tot 3; de masterlijst blijft de statusautoriteit.
3. **Besluit "Plex gaat niet uit"** als `DEC-216 (Plex blijft naast Pleya Server)`. Voorgestelde
   lezing, die Michel bij de merge bekrachtigt of corrigeert:
   - Pleya Server draait blijvend naast Plex; er komt geen productie-switch.
   - S15.9 is daarmee beantwoord: geen migratie nodig als voorwaarde; PS-12 blijft een losse keuze.
   - S15.5 en P8 (de readiness-gate op de testinstance, waar Plex al bleef draaien) blijven als
     bewijs dat de server het zelf kan, maar zijn geen stap naar uitzetten. Wil Michel ze schrappen,
     dan is dat een aparte regelwijziging; dit plan schrapt niets.
   - De architectuurbaseline (Plex en Jellyfin als optionele adapters) verandert niet.

## Golf 1: bewijs op de Mac voor wat al gebouwd is (lokaal, één prompt)

Geen nieuwe code, tenzij een proef een fout vindt (dan een gewone fix-PR). De prompt
(nog niet in de repo; hij gaat mee met de PR die de uitkomst van golf 1 vastlegt) volgt de opzet van de buildprompt van
21 december: eerst testinstance (`PLEYA_INSTANCE=test sh pleya_server/deploy-nas.sh`), productie
pas na Michels OK, één release-worktree, heavy-work-wachtrij.

| Blok | Regels | Bewijs dat ontbreekt |
| --- | --- | --- |
| Uitrol en inlog | C-05-REFRESH, BP-08b bouw | een nacht slaap op Apple TV en iPhone, en aanmelden op de iPhone (migratie 0038 op test en productie en build 471 zijn sinds #726 vastgelegd) |
| NAS-proeven | C-05-DEL (testmount, schakelaar aan), S2.14, S22.4, S22.9-voorwerk, S4.6, X7 | `scripts/chain-smoke.sh` plus de proef per regel op de testinstance |
| Back-up | S25.6 (journey 13), S25.7 | back-up, hersteltest, restore en upgrade over twee schema's op de testinstance; Michel kiest de off-site bestemming en de plek van de back-upsleutel |
| Toestellen | S14.7, S14.3, S18.3-START, S18.3, C05-GAP-1, S19.4, S19.5, X5 | één toestelronde op Apple TV, iPhone en Mac met een vaste checklist; Verify `ios.pleya.start-position` repareren hoort hierbij |
| Push | A-21-PUSH, A-21-PUSH-RICH | getekende iPhone, echte APNs-bezorging, titel en poster, testfilm opruimen |
| Browser op echte server | S8.1 tot S8.7, S13.3, S13.4, S19.3, S20.4, S23.4 | Playwright-journeys tegen de testinstance in plaats van fixtures; S8.7 criterium 4 is Michels oordeel naast de northstar |

Na de ronde: masterlijst bijwerken met datum, build en logverwijzing per regel, in dezelfde PR.

## Golf 2: het bouwwerk dat echt over is (cloud, groene PR's)

Elke PR: gerichte tests, negatieve controle per fix, `scripts/ci_checks.sh`, rapport van één pagina.
Het protocol blijft bevroren; geen van deze punten vraagt een venster, behalve waar het erbij staat.

1. **S16 MCP (security-branch, eigen adversariële review).** G1 (menselijk akkoord voor
   beheertools) en de REST-bypassbescherming; herreview van de generator (S16.5); externe
   clientacceptatie van journey 8 gaat naar golf 3. Het oude plan op `docs/bigp-mcp-roadmap` (commit `1d66b211`)
   is verloren; S16 volgt nu [het gereconstrueerde plan](../2026-12-21-server-mcp/PLAN.md), en G1
   wacht op een protocolvenster.
2. **S22.7 attributie in de app** (TMDB-bron zichtbaar; raakt alle backends niet, alleen Pleya
   Server-metadata) en **S22.8** SSRF-grens met test. S22.8: gemerged met #728, NAS-bewijs open.
3. **S4.3 dekkingspoort (B5)** (bestaat al sinds DEC-155, alleen NAS-bewijs open) en de rest van **S22.1/S22.5** die geen venster vraagt.
4. **S8-rest in Pleya Web:** soortbrede catalogusingang (S8.3), serie-hervatten (S8.5), gevulde
   Series-landing (S8.2). Gemerged met #729; acceptatie tegen een echte server open.
5. **S19.4:** de gedeelde app-UI roept het deel-member aan; test met gemengde bronnen en
   profielwissel. Unified impact benoemen.
6. **S18.6:** golden journey 9 in de Verify-set.
7. **S7.2:** Beheer-pil naar `/admin` (sinds #729 amber en getest). De avatar vraagt een contractveld, dus die blijft open tot
   Michel daar een venster voor opent of hem laat vervallen.
8. **S15.3:** de open rijen van securitymatrix K.2 die lokaal te bewijzen zijn.

Volgorde: 1 eerst (grootste risico), daarna 2 tot 8 gebundeld per domein. WIP-limiet uit de roadmap.

## Golf 3: afsluiten (lokaal, één prompt)

Bundelreview van golf 2, merge door Michel, uitrol test en daarna productie, één TestFlight-build
voor de platforms die geraakt zijn, en een korte toestelronde voor wat golf 2 toevoegde (MCP met
een externe client, attributie, lijsten delen). Masterlijst en ROADMAP in dezelfde PR.

## Besluiten die bij Michel liggen

- De lezing van "Plex gaat niet uit" (golf 0, punt 3).
- X6 (kopie is geen kijkactie): beantwoord op 25 december 2026, de wijziging blijft (DEC-206). Open is
  alleen het bewijs op de server.
- S7.2-avatar: contractveld of laten vervallen.
- S25.7: off-site bestemming en waar de back-upsleutel staat.
- P7, de PS-5-hardwareronde (OVERDUE sinds 25 september): niet `[~]`, dus buiten dit eindpunt,
  maar hij blokkeert elke indiening bij App Review. Kan mee in de toestelronde van golf 1.

## Buiten dit plan

S3, S5.4, S6, S9, S12, S14.4 tot 14.6 (boeken), S21 (realtime), S27 (LAN first), A-21-PUSH-2,
S15.4, S15.8, PS-12. Ze blijven open in de masterlijst en worden niet geschrapt.

## Verificatie

- Golf 0: `scripts/masterlist_counts.sh --check` groen, `scripts/check_authority_merge.sh`,
  linkcheck van de gewijzigde docs, onafhankelijke review.
- Golf 1 en 3: per regel bewijs in de masterlijst (build, datum, log-ID of testnaam);
  `chain-smoke.sh` groen op de testinstance; `capabilities.refresh_attempt` zichtbaar op /info.
- Golf 2: CI groen op elke PR, `pleya_server/scripts/test-db.sh` voor servertests,
  `scripts/check_protocol.sh` ongewijzigd groen, Playwright en Pleya Verify waar UI verandert.
- Klaar is: geen `[~]`-regel meer zonder ofwel `[x]` met bewijs, ofwel een benoemd besluit of
  een `[!]` met reden.

