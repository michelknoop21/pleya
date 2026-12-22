# Licentie-inventaris: wat is afgeleid van Plezy en wat niet

Roadmap: E-02. Unified impact: geen. Dit rapport verandert geen licentie en verplaatst geen code.
Het is geen juridisch advies; de open vragen onderaan horen bij een jurist.

## Aanleiding

Michel wil broncode gesloten kunnen houden (22 december 2026) en vroeg of een ombouw naar Rust
Pleya onder de GPL 3.0 uit haalt. Dat doet het niet: een vertaling van GPL-code naar een andere taal
blijft een afgeleid werk. Wat telt is de herkomst van de code. Dit rapport legt die herkomst vast.

## Methode

- Volledige geschiedenis van `main` (4561 commits). De eerste commit is `a2113c09`, "Initial import:
  Plezy v2.8.0 baseline" (2 juli 2026). Alles in die commit komt van upstream.
- Vergelijking van die basis met `HEAD` per map, en met de huidige upstream (`edde746/plezy`, GPL-3.0).
- Na de basis staat er geen overname uit upstream meer in de commitberichten. Dat is een aanwijzing,
  geen bewijs: losse stukken kunnen zonder vermelding zijn overgenomen.

## Indeling

| Onderdeel | Herkomst | Bewijs | Kan gesloten? |
| --- | --- | --- | --- |
| `lib/`, `test/` | Basis van Plezy plus eigen werk, door elkaar | Basis had 159.299 regels handgeschreven Dart in `lib/`; daarvan zijn er hooguit 15.082 verwijderd of herschreven, er kwamen 243.280 bij. Van de 694 basisbestanden bestaan er nog 681, waarvan 266 ongewijzigd | Nee, afgeleid werk |
| `android/`, `ios/`, `macos/`, `tvos/`, `linux/`, `windows/` | In de basis | `git ls-tree a2113c09` | Nee |
| `shared/` | In de basis (3 bestanden, nu 5) | idem | Nee |
| `server/` (relay, Go) | In de basis, daarna 433 regels erbij | idem; upstream heeft dezelfde map | Nee |
| `website/` | In de basis, daarna grotendeels herschreven (9.414 erbij, 3.240 eraf) | idem; upstream heeft dezelfde map | Niet zonder per bestand te kijken |
| `pleya_server/` | Nieuw, eerste commit `2120c4bc` (18 aug 2026) | Niet in de basis en niet in upstream | Kandidaat |
| `pleya_web/` | Nieuw, eerste commit `de8bdb2f` (19 aug 2026) | idem | Kandidaat |
| `share_server/` | Nieuw, eerste commit `d6a0f0bb` (11 jul 2026) | idem | Kandidaat |
| `plugins/pleya_aware/` | Nieuw (`8ae5980b`, 22 jul 2026) | idem | Eigen code, maar wordt in de app meegebouwd; de app-build blijft GPL |
| `pleya_verify/` | Nieuw (`9c1a9195`, 28 aug 2026) | idem | Eigen code zonder import van `package:pleya/`; kandidaat, al heeft het zonder de app geen nut |
| `third_party/` | Code van derden met eigen licenties | `third_party/upstream.json` | Niet van Michel |

## Aandachtspunten bij de kandidaten

1. **`pleya_web/package.json` zegt zelf `"license": "GPL-3.0-only"`.** Wie de enige rechthebbende is
   mag dat voor nieuwe versies wijzigen, maar zolang het er staat is het de aangeboden licentie.
2. **Geen van de kandidaten heeft een eigen `LICENSE`.** De `LICENSE` in de root (GPL-3.0) geldt nu
   voor de hele repo, en `NOTICE` zondert alleen naam, logo en Big P uit.
3. **Twee overnames uit de app gevonden:**
   - `pleya_server/internal/logging/redact.go:58`: de lijst veldnamen is "letterlijk overgenomen uit
     de Dart-vorm". `lib/utils/app_logger.dart` en `lib/utils/log_redaction_manager.dart` bestonden al
     in de basis. Of juist deze lijst van upstream komt of van Michel is niet uitgezocht.
   - `pleya_web/src/lib/components/NavIcon.svelte:4`: paden uit `assets/icons/nav/`. Die iconen staan
     niet in de basis (0 bestanden) en zijn dus later toegevoegd.
   Er is alleen op commentaar gezocht. Een bestand-voor-bestandvergelijking is niet gedaan.
4. **Gepubliceerd blijft gepubliceerd.** De repo wordt in de roadmap "de publieke GPL-repo" genoemd.
   Wat daar onder GPL heeft gestaan mag iedereen die het heeft blijven gebruiken. Sluiten werkt alleen
   voor nieuwe versies.
5. **De servercontainer bevat ffmpeg.** Dat is een los programma, maar wie de image verspreidt moet
   aan de licentie van die ffmpeg-build voldoen. Welke opties de build heeft is hier niet nagekeken.
6. **Afhankelijkheden** (`go.mod`, `pleya_web/package.json`) zijn niet per licentie nagelopen.

## Auteurs

4561 commits: Michel Knoop (drie adressen, samen 4260), "Claude" (288), github-actions (9),
copilot-swe-agent (1, een merge) en "Michel Adriaenssen" (3 commits op 1 oktober 2026 in
`lib/services`, `lib/screens` en `test/services`). Als dat laatste een andere persoon is, heeft die
auteursrecht op zijn bijdrage. Die bijdrage zit in de app en raakt de kandidaten niet.

## Wat dit betekent

- De app blijft GPL-3.0 zolang hij op Plezy gebouwd is. Dat verandert alleen met toestemming van
  edde746 (en eventuele andere upstream-bijdragers) of met een clean-room herbouw zonder de bestaande
  code als voorbeeld. De taal maakt daarbij niet uit.
- Pleya Server, Pleya Web en de Share-server zijn losse programma's die via een protocol met de app
  praten en niet uit upstream komen. Dat zijn de onderdelen waar een eigen licentie haalbaar lijkt,
  op dezelfde manier als DEC-181 dat voor Big P regelde.

## Open vragen voor een jurist

1. Is Michel enige rechthebbende op de kandidaten, gegeven dat een deel met AI-hulp geschreven is?
2. Maakt de koppeling via het Pleya-protocol de server en de app tot afzonderlijke werken in de zin
   van de GPL? (Waarschijnlijk wel, maar dit is de vraag waar het op aankomt.)
3. Wat betekent punt 3 (de overgenomen lijst) als die van upstream blijkt te komen?
4. libmpv in de app: LGPL of GPL, afhankelijk van de build, en wat dat betekent op iOS en tvOS.

## Niet gedaan

Geen licentiewijziging, geen verplaatsing naar een private repo, geen aanpassing van `NOTICE`. Dat
zijn besluiten van Michel, elk met een eigen beslisrecord.
