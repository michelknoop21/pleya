# Pleya Server: restlijst van de bezige regels

Datum: 21 december 2026. Roadmap: C-05. Basis: `main` op `7739bb64`.

Dit is een werklijst, geen statusbron. De status staat in
[`PLEYA-SERVER-MASTERLIST.md`](../PLEYA-SERVER-MASTERLIST.md); daar staan ook het bewijs en de volledige open
punten per regel. Hier staat per regel die op `[~]` staat in één zin wat er nog ontbreekt, en wat
voor soort werk dat is. Michel koos op 21 december 2026 om eerst deze regels af te ronden voordat
er iets nieuws start, en dat Plex in het eigen huishouden niet uitgaat (DEC-216 (Plex blijft)); het productdoel en de Plex-off gate blijven.

Soorten werk:

- **code**: er moet nog iets gebouwd worden; dat kan in een cloudsessie tot een groene PR.
- **NAS**: een proef of uitrol op de testinstance of productie, op de Mac.
- **toestel**: een ronde op Apple TV, iPhone, iPad of Mac.
- **browser**: Pleya Web tegen een echte server in plaats van fixtures.
- **besluit**: wacht op Michel.

## Uitrol en inlog

| Regel | Wat ontbreekt | Soort |
| --- | --- | --- |
| C-05-REFRESH | Uitrol op test en productie en TestFlight 471 zijn gedaan (21 december, DEC-204). Open: een nacht slaap op Apple TV, het inloggedrag op iPhone en zo nodig toestel- en serverlog naast elkaar | toestel |
| BP-08b bouw | Productie-serverupgrade en fysieke acceptatie | NAS, toestel |
| BP-08b ontwerp | Geen open punt in de regel; gaat dicht met BP-08b bouw | besluit |

## Proeven op de testinstance

| Regel | Wat ontbreekt | Soort |
| --- | --- | --- |
| C-05-DEL | Proef op een testmount met `PLEYA_SERVER_ALLOW_MEDIA_DELETE` aan, ook via het webscherm | NAS, browser |
| C05-GAP-2 | Geen criterium in de regel; een proef na uitrol (één titel en een serie verversen) | NAS |
| C05-GAP-3 | Geen criterium in de regel; een proef na uitrol (volgende scan zichtbaar) | NAS |
| X7 | Uitrol en een proef van legen en opnieuw ophalen | NAS |
| S2.14 | NAS- en vervangingsacceptatie | NAS |
| S4.4, S4.6, S22.4 | NAS-acceptatie van de ladder, het cachebeheer en het automatische artwork | NAS |
| S22.8 | Volledige bestandsscan, echte provider- en artworkketen, NAS | NAS |
| S25.6 | Journey 13: back-up, hersteltest, titel erbij, restore, upgrade over twee schema's | NAS |
| S25.7 | Off-site kopie met een hersteltest vanaf die kopie | besluit, NAS |
| X5 (activiteit) | De NAS draait het endpoint; de clientkant is met PR #573 geland | NAS |
| X5 (`external_ids`) | Visueel en toestelbewijs, productie | NAS, toestel |

## Toestelronde

| Regel | Wat ontbreekt | Soort |
| --- | --- | --- |
| S14.7 | Meting op een echte Apple TV (mpv op de streamsessie na een tunnelonderbreking) | toestel |
| S14.3 | Filterscherm op tvOS-hardware | toestel |
| S18.3-START | Verify `ios.pleya.start-position` repareren (bleef na `sign_in` buiten `screen.discover`); een ronde in hls.js, AVPlayer en mpv met segmenten die niet op nul beginnen; toestelronde op iPhone, Apple TV en macOS; Android, Windows en Linux vragen een meting | toestel, browser, code |
| S18.3 | Niet op een toestel gezien | toestel |
| C05-GAP-1 | Toestelronde | toestel |
| S19.4 | Native beelden op touch, toetsenbord en D-pad; test met gemengde bronnen en een profielwissel; de gedeelde UI roept het deel-member nog niet aan | code, toestel |
| S19.5 | Verify-bundel uit L.5 op een toestel, NAS | toestel, NAS |
| A-21-PUSH | Getekende iPhone en echte APNs-bezorging | toestel |
| A-21-PUSH-RICH | Installatie openen voor sleutelregistratie, echte titel en poster op de iPhone, testfilm opruimen | toestel |

## Pleya Web tegen een echte server

| Regel | Wat ontbreekt | Soort |
| --- | --- | --- |
| S8.1 | Volledige Home-acceptatie; boekenrijen vallen buiten dit plan | browser |
| S8.2 | Volledige acceptatie tegen een echte server (de gevulde Series-landing is gemerged met #729) | browser |
| S8.3 | Volledige acceptatie tegen een echte server (de soortbrede ingang is gemerged met #729); één raster over bibliotheken heen vraagt een contractwijziging | browser, besluit |
| S8.5 | Volledige acceptatie tegen een echte server (serie-hervatten is gemerged met #729); de server geeft `watched_episode_count: 0` voor een serie met een bekeken aflevering | code (server), browser |
| S8.6 | Echte Plex Home-binder niet gedraaid | browser |
| S8.7 | Criterium 4: schermen 06, 07, 11b en 19 naast de northstar, met artwork | besluit |
| S13.3 | Volledige lifecycle- en compatibiliteitsacceptatie, onafhankelijke review | browser |
| S13.4 | Niet op een groot bestand of achter een echte proxy gezien | browser |
| S19.3 | Tegen een echte server | browser |
| S20.4 | Niet tegen een echte server gezien; boeken in de geschiedenis vallen buiten dit plan | browser |
| S23.4 | Niet tegen een echte server gezien; ruimte per toestel en browserdownload vallen buiten dit plan | browser |
| S7.2 | Alleen de avatar: die vraagt een contractveld (de Beheer-ingang naar `/admin` is sinds #729 amber en getest) | besluit, code |

## Bouwwerk

| Regel | Wat ontbreekt | Soort |
| --- | --- | --- |
| S16.3 | G1 (menselijk akkoord voor beheertools) en bescherming tegen een REST-omweg; security-branch | code |
| S16.1, S16.2, S16.4 | Open grenzen uit het lokale bewijs (`qa/2026-11-05-server-mcp.md`) | code |
| S16.5 | Onafhankelijke herreview van de generator | code |
| S16.6 | Externe clientacceptatie van journey 8 | toestel |
| S4.1 | Gaat dicht met de NAS-proef van S22; het parserdeel is gereed | NAS |
| S4.3 | De dekkingspoort (B5) bleek al gebouwd en getest sinds DEC-155; alleen de proef op de testinstance met een echte bibliotheek ontbreekt | NAS |
| S22.1, S22.5 | Editor, locks en artworkpins volledig accepteren, productie | code, NAS |
| S22.2, S22.3 | Geen open punt in de regel buiten de NAS-meting | NAS |
| S22.7 | Attributie in de app; provider- en commerciële acceptatie | code, besluit |
| S18.6 | Golden journey 9 in de Verify-set | code |
| S15.3 | Effectieve DSM-rechten, behoud van bestaande sleutels en de volledige securitymatrix K.2 | code, NAS |

## Besluiten en registergaten

| Wat | Stand |
| --- | --- |
| X6, kopie is geen kijkactie | `[~]`; op 25 december 2026 besloot Michel dat de wijziging blijft (DEC-206). Code en contract staan sinds #579 op `main`; op de server nakijken en een proef met een echte tweede bron staan open |
| S7.2-avatar | Contractveld (`User` heeft geen beeld) of laten vervallen |
| S25.7 | Off-site bestemming en waar `PLEYA_SERVER_BACKUP_KEY` buiten de NAS staat |
| P7, PS-5-hardwareronde | Niet `[~]` en dus buiten dit plan, maar OVERDUE sinds 25 september 2026 en blokkerend voor App Review; kan mee in de toestelronde |
| Ongenummerde besluiten | Elf eerdere koppen in `docs/DECISIONS.md` heten nog `DEC-XXX`, ook besluiten die al gemerged en geaccepteerd zijn (onder meer media verwijderen, startpositie, drie servergaten, bibliotheekonderhoud, companion-ticket; het refresh-pogingskenmerk is inmiddels DEC-204), terwijl AGENTS.md het nummer bij de merge toekent. Een aparte docs-PR geeft ze nummers en zet de verwijzingen om |

## Buiten dit plan

Boeken (S3, S5.4, S6, S9, S12, S14.4 tot 14.6), realtime (S21), LAN first (S27), A-21-PUSH-2, S15.4,
S15.8 en PS-12. Ze blijven open in de masterlijst; niets is geschrapt.
