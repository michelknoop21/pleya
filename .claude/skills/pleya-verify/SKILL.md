---
name: pleya-verify
description: Bewijst een UI-, focus-, navigatie- of layoutwijziging in Pleya met een Pleya Verify-scenario en de schermafdrukken uit de bundel. Gebruik na elke wijziging die een scherm raakt, voor je zegt dat het werkt, bij "/pleya-verify", "laat zien dat het werkt", "verify dit scherm" of een vraag om beeldbewijs. Niet voor pure backend- of protocolwijzigingen.
---

# /pleya-verify

De gids is `docs/testing/pleya-verify-for-agents.md`. Deze skill is de volgorde; de regels en
de uitzonderingen staan in de gids en gaan voor.

## Volgorde

1. **Kan het doel draaien?** tvOS: `scripts/tvos_sim.sh doctor`. Komt die niet schoon terug,
   dan draai je geen tvOS-scenario. iOS en macOS hebben geen aparte controle: een ontbrekende
   toolchain komt als `ERROR` uit `run`.
2. **Welk scenario?** `pleya_verify/impact-map.yaml` koppelt paden aan scenariotags.
   `dart run bin/verify.dart list scenarios --json` vanuit `pleya_verify/runner` toont wat er is.
   Ontbreekt een scenario voor het scherm, schrijf er een volgens "Writing a new scenario" in de
   gids, met asserties op het element dat je veranderde.
3. **Eerst valideren, dan draaien.** `validate` kost niets; `run --json` bouwt en start. Eén
   scenario tegelijk per simulator, ook vanuit andere worktrees.
4. **Lees de bundel.** Open `report.md` en de schermafdrukken onder `screenshots/` in
   `.build/pleya-verify/<run-id>/`. Een uitslag zonder de bundel gelezen te hebben is een gok.
5. **Probeer ook wat moet mislukken.** Laat bij een gedragswijziging zien dat de oude fout weg
   is: draai het scenario een keer zonder je fix, of noem welke assertie zonder de fix faalt.
6. **Manifest.** Zet in het branchrapport per beeld: scherm, formaat, bestand in de bundel.

## Bij FAILED

De gids, sectie "On failure": eerst het rapport en de schermafdruk, dan de productcode. Een
assertie losser maken om groen te krijgen is geen fix.

## Als het niet kan

Geen simulator of geen macOS-runner (zoals in een cloudsessie): zeg precies welk bewijs
ontbreekt en meld het werk niet als geverifieerd. Hardwaregedrag op de Apple TV vraagt een
toestelrun met een TestFlight-build (`docs/TESTFLIGHT.md`); een private build rechtstreeks op het
toestel is vervallen.
