# Roadmap deviation proposal: S16 eindigt bij G1 plus één echte MCP-clientproef

**Status:** besluit Michel, 21 december 2026, met zijn keuzes 1 en 2 uit het contractvoorstel van dezelfde dag. Wordt van kracht na onafhankelijke review en merge.
**Betreft:** [docs/ROADMAP.md](ROADMAP.md) (C-05, S16),
[docs/PLEYA-SERVER-MASTERLIST.md](PLEYA-SERVER-MASTERLIST.md) (S16.1 tot en met S16.6),
[het MCP-plan](plans/2026-12-21-server-mcp/PLAN.md).

Dit voorstel volgt de zes onderdelen uit
[hoofdstuk 23.1](pleya-server-architecture.md#231-de-roadmap-is-een-contract).

## 1. De oorspronkelijke aanname

S16 volgde een apart Big P/MCP-plan met de fasen G0 tot en met G5 en vier afzonderlijke
clientproeven. Dat plan lag op branch `docs/bigp-mcp-roadmap`, commit `1d66b211`. De rest van S16
zou na G1 doorlopen in G2 tot en met G5.

## 2. De nieuwe bevinding

Het plan is verloren: niet op de remote en niet op Michels Mac (21 december 2026). Van G2 tot en
met G5 zijn alleen de namen bekend, plus de zin "de vier afzonderlijke clientketens van G4/G5".
Wat erin stond, is niet terug te halen.

## 3. Waarom de roadmap daardoor niet meer klopt

S16 verwijst naar scope die niemand kan inzien. Zonder ingreep zou een agent die scope gaan
reconstrueren uit vermoedens, of zou S16 nooit dicht kunnen omdat het eindpunt onbekend is.

## 4. De voorgestelde wijziging

S16 is klaar wanneer:

1. G1 gebouwd is volgens het [contractvoorstel](pleya-server-mcp-g1-contract-proposal.md), na een
   apart geopend protocolvenster, met de negatieve controles daaruit;
2. één echte externe MCP-client op de testinstance een operation voorbereidt, Michel die goedkeurt
   en de uitvoering in de audit terug te zien is (golden journey 8, S16.6);
3. klasse C pas als klaar telt wanneer de hele keten over HTTPS getest is. S16 mag sluiten
   terwijl klasse C nog `secure_context_required` meldt; C staat dan als benoemde rest bij S16.3
   tot er een HTTPS-route is (keuze 2 in het contractvoorstel).

G2 tot en met G5 worden niet gereconstrueerd. Ze komen alleen terug als er een concrete behoefte
is, en dan als nieuw voorstel met eigen scope.

## 5. Gevolgen voor latere fasen

- MCP staat niet in de [vervangingsmatrix](PLEYA-SERVER-REPLACEMENT-MATRIX.md). Het
  contractvoorstel laat de REST-routes voor menselijke sessies ongemoeid, dus beheer vanuit Pleya
  Web en de app (onder meer "Scan starten vanuit de client" en "Bibliotheek toevoegen en
  verwijderen") blijft werken, ook rollen wijzigen: de passkey voor een rolwijziging geldt alleen
  voor API-tokens (keuze 1 in het contractvoorstel). De matrixrij "Gebruikers met rollen" wordt
  niet geraakt.
- Een later G2-voorstel kan op de operations-laag voortbouwen; of dat een migratie van G1-data
  vraagt, beoordeelt dat voorstel.
- Bij de afsluiting van S16 hoort een Roadmap Drift Check ([hoofdstuk 23.1](pleya-server-architecture.md#231-de-roadmap-is-een-contract)).
- C-07 (LAN first, TLS thuis) blijft een eigen pakket. Het neemt de planning van S16 niet over:
  A, A2 en B gaan door zonder HTTPS.

## 6. Welke scope vervalt

- G2 tot en met G5, voor zover ze ooit iets anders inhielden dan G1.
- Drie van de vier clientproeven: S16 eist er één.

Uitgesteld, niet geschrapt: gebruikers aanmaken en API-tokens uitgeven via MCP blijven
"voorlopig" buiten MCP (Michel). Ze komen terug als nieuw voorstel wanneer er behoefte is.

## Aanvulling 23 december 2026: de clientproef vervalt

Besluit Michel, 23 december 2026 ("Beide laten vervallen"),
[DEC-XXX (proeven vervallen)](DECISIONS.md#dec-xxx-proeven-vervallen). De tekst hierboven blijft
staan zoals hij op 21 december is besloten; dit vult hem aan.

Michel koos dat de proef met een echte MCP-client niet meer gedaan wordt. Over de sluiting van S16
zei de gekozen optie niets. De punten hieronder zijn daarom de gevolgtrekking van de regie voor deze
deviation, niet apart door hem bevestigd; hij kan ze terugdraaien.

- Punt 2 van hoofdstuk 4 houdt de sluiting van S16 niet meer tegen: S16 eist geen proef met een
  echte externe MCP-client meer. In de Mac-ronde van bundel 1 is de proef op verzoek overgeslagen
  ([bewijs](qa/2026-12-23-bundel-1-g1.md)).
- S16 sluit dan op punt 1 (G1 gebouwd volgens het contractvoorstel, met de negatieve controles
  daaruit), op wat de rijen S16.1 tot en met S16.6 in de masterlijst zelf nog open hebben, en op de
  Roadmap Drift Check uit hoofdstuk 5. Dit besluit zet geen rij op gereed.
- Als benoemde rest blijven: bij S16.6 dat voorbereiden, goedkeuren en de uitvoering in de audit
  niet met een echte client op de testinstance zijn aangetoond; bij S16.3 klasse C over HTTPS
  (punt 3 van hoofdstuk 4, ongewijzigd), met de echte passkey op iPhone en Mac en Michels keuze over
  passkey verwijderen.
- Hoofdstuk 6 wordt daarmee: alle vier de clientproeven vervallen.
- Terug te draaien door de proef alsnog op de testinstance te doen; de stappen staan in de
  [prompt van bundel 1](plans/2026-12-21-pleya-afmaken/prompts/bundel-1-g1-en-app-fixes.md), stap 4.
