# Licentie-inventaris: wat is afgeleid van Plezy en wat niet

Roadmap: E-02. Unified impact: geen. Dit rapport verandert geen licentie en verplaatst geen code.
Het legt herkomst van bestanden vast. Wat dat juridisch betekent is een inschatting, geen
vastgestelde status en geen juridisch advies; de open vragen onderaan horen bij een jurist.

Aanvulling van 26 december: de pakketten, meegebouwde bibliotheken, lettertypen en beelden, plus een
checklist voor de publieke release, staan in [Licentiefeiten](2026-12-26-licentiefeiten.md).

## Aanleiding

Michel wil broncode gesloten kunnen houden (22 december 2026) en vroeg of een ombouw naar Rust
Pleya onder de GPL 3.0 uit haalt. Naar onze inschatting niet: een vertaling van GPL-code naar een
andere taal geldt doorgaans als afgeleid werk, omdat de herkomst van de code telt en niet de taal
(te toetsen, zie de open vragen). Dit rapport legt die herkomst vast.

## Methode

- Volledige geschiedenis van `main` (4561 commits). De eerste commit is `a2113c09`, "Initial import:
  Plezy v2.8.0 baseline" (2 juli 2026). Alles in die commit komt van upstream.
- Vergelijking van die basis met `HEAD` per map, en met de huidige upstream (`edde746/plezy`, GPL-3.0).
- Na de basis staat er geen overname uit upstream meer in de commitberichten. Dat is een aanwijzing,
  geen bewijs: losse stukken kunnen zonder vermelding zijn overgenomen.

## Indeling

| Onderdeel | Herkomst | Bewijs | Inschatting: kan gesloten? |
| --- | --- | --- | --- |
| `lib/`, `test/` | Basis van Plezy plus eigen werk, door elkaar | Basis had 159.299 regels handgeschreven Dart in `lib/`; daarvan zijn er hooguit 15.082 verwijderd of herschreven, er kwamen 243.280 bij. Van de 694 basisbestanden bestaan er nog 681, waarvan 266 ongewijzigd | Nee, waarschijnlijk afgeleid werk |
| `android/`, `ios/`, `macos/`, `tvos/`, `linux/`, `windows/` | In de basis | `git ls-tree a2113c09`; niet per bestand bekeken | Waarschijnlijk niet |
| `shared/` | In de basis (3 bestanden, nu 5) | idem | Waarschijnlijk niet |
| `server/` (relay, Go) | In de basis, daarna 433 regels erbij | idem; upstream heeft dezelfde map | Waarschijnlijk niet |
| `website/` | In de basis, daarna grotendeels herschreven (9.414 erbij, 3.240 eraf) | idem; upstream heeft dezelfde map | Niet zonder per bestand te kijken |
| `pleya_server/` | Nieuw, eerste commit `2120c4bc` (18 aug 2026) | Niet in de basis en niet in upstream | Kandidaat |
| `pleya_web/` | Nieuw, eerste commit `de8bdb2f` (19 aug 2026) | idem | Kandidaat |
| `share_server/` | Nieuw, eerste commit `d6a0f0bb` (11 jul 2026) | idem | Kandidaat |
| `plugins/pleya_aware/` | Nieuw (`8ae5980b`, 22 jul 2026) | idem | Eigen code, maar wordt in de app meegebouwd; de app-build blijft GPL |
| `pleya_verify/` | Nieuw (`9c1a9195`, 28 aug 2026) | idem | Eigen code zonder import van `package:pleya/`, maar met een port uit de app (zie punt 3); zonder de app heeft het geen nut |
| `third_party/` | Code van derden met eigen licenties | `third_party/upstream.json` | Niet van Michel |

## Aandachtspunten bij de kandidaten

1. **Twee onderdelen noemen zelf de GPL.** `pleya_web/package.json` zegt `"license": "GPL-3.0-only"`
   en `plugins/pleya_aware/ios/pleya_aware.podspec` zegt `GPL-3.0`. Zolang dat er staat leest een buitenstaander dat
   als de aangeboden licentie. Of en hoe dat voor nieuwe versies kan veranderen is een vraag voor de jurist.
2. **Geen van de kandidaten heeft een eigen `LICENSE`.** De enige licentietekst in de repo is de
   `LICENSE` in de root (GPL-3.0). `NOTICE` zondert alleen naam en logo van Pleya uit. De uitzondering
   voor Big P is besloten (DEC-181) maar nog niet uitgevoerd: E-05 staat op "Gepland", met eerst een
   juridische toets.
3. **Overnames uit de app in de nieuwe mappen.** Gezocht op commentaar, niet bestand voor bestand
   vergeleken; er kunnen er meer zijn.
   - `pleya_server/internal/logging/redact.go` noemt zichzelf een port van de denylist uit de app
     (patronen en volgorde, niet alleen de lijst op regel 58). `pleya_verify/runner/lib/src/redact.dart`
     is een port van dezelfde `LogRedactionManager`. Het bronbestand
     `lib/utils/log_redaction_manager.dart` bestond in de basis, maar de lijst veldnamen staat daar
     niet in: die kwam erbij in `54336610` (Michel Knoop, 18 augustus 2026). Hoeveel van de rest van
     de port op basiscode teruggaat is niet uitgezocht.
   - `pleya_web/src/styles/tokens.css` neemt de waarden letterlijk over uit `lib/theme/mono_theme.dart`,
     `lib/theme/mono_tokens.dart` en `lib/utils/layout_constants.dart`. Die drie bestanden bestonden in
     de basis (189, 90 en 74 regels) en zijn sindsdien gegroeid (295, 191 en 121). Welke waarden van
     upstream komen is niet uitgezocht.
   - `pleya_web/src/lib/components/NavIcon.svelte` neemt paden over uit `assets/icons/nav/`. Die iconen
     staan niet in de basis; Michel voegde ze toe op 5 en 6 juli 2026 (`eca49d77`, `4566f074`, "uit de
     sidebar-mockup"). Wie de glyphs tekende en onder welke voorwaarden is niet vastgesteld. Twee
     van de glyphs in dat bestand (`book` en `person`) komen niet uit die map: volgens het bestand zelf
     zijn ze voor web getekend.
4. **Gepubliceerd blijft gepubliceerd.** De repo wordt in de roadmap "de publieke GPL-repo" genoemd.
   Naar onze inschatting (in lijn met DEC-181) mag iedereen die een onder GPL gepubliceerde versie
   heeft die blijven gebruiken, en werkt sluiten alleen voor nieuwe versies.
5. **De servercontainer bevat ffmpeg uit Debian.** `pleya_server/Dockerfile` installeert het pakket
   `ffmpeg=7:5.1.9-0+deb12u1`. De `debian/rules` van die versie bevat `--enable-gpl` en
   `--enable-version3`; voor welke bouwvariant de tweede vlag geldt is niet uitgezocht. Wie de image
   verspreidt moet voor ffmpeg aan de GPL voldoen. ffmpeg draait als los programma naast de server.
6. **Afhankelijkheden, nagelopen op 22 december 2026.**
   - `pleya_server/go.mod`: de licentietekst van alle 26 modules (direct en indirect) is uit de
     gepinde versie gelezen. MIT, BSD of Apache-2.0; het MCP-SDK zit in een overgang van MIT naar
     Apache-2.0. Geen copyleft.
   - `pleya_web/package.json`: de runtime-pakketten zijn `hls.js` (Apache-2.0) en `openapi-fetch`
     (MIT). De ontwikkelpakketten zijn MIT of Apache-2.0, op `axe-core` en `@axe-core/playwright`
     na (MPL-2.0, alleen in tests). Gelezen uit het licentieveld van de nieuwste versie in het
     npm-register, niet uit de gepinde versie, en zonder de indirecte pakketten uit `bun.lock`.
     Op 26 december wel nagelopen, met de gepinde versies.
   - `share_server/pubspec.yaml`: `crypto` (BSD-3-Clause) en `cryptography` (Apache-2.0), volgens
     pub.dev. Indirecte pakketten zijn niet nagelopen.

## Auteurs

4561 commits: Michel Knoop (drie adressen, samen 4260), "Claude" (288), github-actions (9),
copilot-swe-agent (1, een merge) en "Michel Adriaenssen" (3 commits op 1 oktober 2026 in
`lib/services`, `lib/screens` en `test/services`). Als dat laatste een andere persoon is, heeft die
auteursrecht op zijn bijdrage. Die bijdrage zit in de app en raakt de kandidaten niet.

## Wat dit betekent

Inschatting, te toetsen:

- De app blijft GPL-3.0 zolang hij op Plezy gebouwd is. De gebruikelijke uitwegen zijn toestemming
  van edde746 (en eventuele andere upstream-bijdragers) of een clean-room herbouw zonder de bestaande
  code als voorbeeld. Die herbouw staat hier alleen als juridische optie: `docs/ROADMAP.md` sluit een
  herbouw van de client uitdrukkelijk uit.
- Pleya Server, Pleya Web en de Share-server zijn losse programma's die via een protocol met de app
  praten en als map niet uit upstream komen. Daar lijkt een eigen licentie het best haalbaar, mits de
  overnames uit punt 3 zijn opgehelderd. DEC-181 is geen precedent voor code: het gaat over beelden en
  stem, en laat de code rond Big P onder de GPL.

## Open vragen voor een jurist

1. Is Michel enige rechthebbende op de kandidaten, gegeven dat een deel met AI-hulp geschreven is?
2. Maakt de koppeling via het Pleya-protocol de server en de app tot afzonderlijke werken in de zin
   van de GPL? (Waarschijnlijk wel, maar dit is de vraag waar het op aankomt.)
3. Wat betekenen de overnames uit punt 3 voor de kandidaten, en zijn overgenomen waarden (kleuren,
   maten, een lijst veldnamen) überhaupt beschermd?
4. Klopt de aanname dat een vertaling naar een andere taal afgeleid werk blijft, en wat is er nodig
   voor een houdbare clean-room herbouw?
5. Pleya is zelf GPL-3.0, als fork van Plezy met code van edde746 en andere bijdragers. Op Apple en
   Android bevat de app bovendien GPL-builds van mpv en FFmpeg (gelezen in de binaries op 26 december; de
   andere platforms staan in [Licentiefeiten](2026-12-26-licentiefeiten.md)). Wat betekent dat voor de
   App Store en TestFlight, en van wie is toestemming nodig?

## Niet gedaan

Geen licentiewijziging, geen verplaatsing naar een private repo, geen aanpassing van `NOTICE`. Dat
zijn besluiten van Michel, elk met een eigen beslisrecord.
