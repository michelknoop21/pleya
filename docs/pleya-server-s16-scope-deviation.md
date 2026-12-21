# Roadmap deviation proposal: S16 eindigt bij G1 plus één echte MCP-clientproef

**Status:** besluit Michel, 21 december 2026. Wordt van kracht na onafhankelijke review en merge.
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
3. klasse C pas als klaar telt wanneer de hele keten over HTTPS getest is. Tot dan mag S16 dicht
   met klasse C als `secure_context_required`, met die beperking benoemd in S16.3.

G2 tot en met G5 worden niet gereconstrueerd. Ze komen alleen terug als er een concrete behoefte
is, en dan als nieuw voorstel met eigen scope.

## 5. Gevolgen voor latere fasen

- MCP staat niet in de [vervangingsmatrix](PLEYA-SERVER-REPLACEMENT-MATRIX.md). Deze verkleining
  maakt dus geen essentiële serverfunctie onmogelijk of duurder.
- De operations-laag en WebAuthn uit G1 zijn ook bruikbaar voor gewone beheerknoppen in Pleya
  Web. Een later G2-voorstel kan erop voortbouwen zonder migratie van G1-data.
- C-07 (LAN first, TLS thuis) blijft een eigen pakket. Het neemt de planning van S16 niet over:
  A, A2 en B gaan door zonder HTTPS.

## 6. Welke scope vervalt

- G2 tot en met G5, voor zover ze ooit iets anders inhielden dan G1.
- Drie van de vier clientproeven: S16 eist er één.
- Via MCP: gebruikers aanmaken, API-tokens uitgeven en wachtwoorden zetten. Die blijven buiten
  MCP (klasse D).
