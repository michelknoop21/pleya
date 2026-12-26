# Een programma via MCP koppelen

Dit is lokale documentatie; er is geen NAS- of productievrijgave. De serverkant van het menselijke akkoord (G1) is gemerged in PR #738 op 22 december 2026: een agent bereidt een wijziging voor, een mens keurt haar goed. Goedkeuren doe je in Pleya Web onder Mijn Pleya, bij Voorgestelde wijzigingen. Voor ingrijpend beheer heb je daar een passkey en een HTTPS-adres nodig. Gebruik dit pakket nog niet voor agentbeheer: de proef met een echte MCP-client moet nog gebeuren.

Roadmap C-05/S16. Gebruik dit na acceptatie en uitrol van de MCP-kandidaat. Het document bewijst geen bestaande NAS-uitrol van deze functionaliteit.

Open Beheer, Beveiliging, Agents en API-tokens. MCP staat na een upgrade standaard uit zolang de instelling nooit is opgeslagen. Kies MCP inschakelen. Het paneel leest daarna het actuele adres, het aantal tools en de toollijst van de server.

Maak een afzonderlijk API-token aan voor het programma. Kies uitsluitend alleen lezen. Een beheertoken kan wijzigingen voorbereiden, maar nooit goedkeuren. Accounts aanmaken, wachtwoorden zetten en API-tokens uitgeven kan geen enkel API-token. Geef een programma nooit je eigen inlogsessie: de server ziet dat programma dan als jou en vraagt geen akkoord. Het geheim is slechts eenmaal zichtbaar. Kopieer vervolgens de MCP-configuratie en vervang de placeholder `<API_TOKEN>` in de configuratie van het programma. De kopieerknop leest of kopieert geen bestaande sessiecredential.

Een configuratie heeft deze vorm, met het eigen serveradres:

```json
{
  "mcpServers": {
    "pleya": {
      "type": "http",
      "url": "http://127.0.0.1:8832/mcp",
      "headers": {"Authorization": "Bearer <API_TOKEN>"}
    }
  }
}
```

Laat het programma eerst initialiseren en de tools opvragen. Begin met `listLibraries`: de lijst moet dezelfde bibliotheken tonen als het account achter het token. Een leestoken ziet de leestools en ook tools om eigen wijzigingen voor te bereiden, uit te voeren of te annuleren, maar de server weigert het voorbereiden met zo'n token. Het mag geen instelling wijzigen. Bij HTTP 429 wacht het programma volgens `Retry-After` voordat het opnieuw aanvraagt. Een bevestiging die de agent zelf invult telt niet als akkoord. Rechtstreeks via REST geldt per soort token:

- Een beheertoken krijgt op een beheerroute van klasse B of C `403 operation.approval_required`: eerst voorbereiden, dan een menselijk akkoord.
- Een token zonder beheerrol of beheerbereik wordt daar ook geweigerd, meestal met een 404. Bij het delen van een collectie is het `403 auth.scope_insufficient`.
- Een account aanmaken, een wachtwoord zetten, een API-token uitgeven of een titel verwijderen wordt voor elk API-token geweigerd. Een beheertoken krijgt `403 auth.scope_insufficient`.
- De meeste acties op het eigen account (klasse A en A2, zoals de geschiedenis wissen) voert een beheertoken via REST wel zonder akkoord uit.
- Een leestoken kan geen geschiedenis wissen, lijsten wijzigen of het delen van activiteit aanpassen. Via REST kan het nog wel favorieten, waarderingen, spoorvoorkeuren, kijkstatus en downloads van het eigen account wijzigen en eigen sessies intrekken. Er is nu geen token dat via REST helemaal niets kan wijzigen.

Een ingetrokken token werkt ook niet meer voor volgende MCP-aanvragen. MCP uitschakelen sluit het transport voor nieuwe aanvragen; de gewone API blijft beschikbaar. De migraties 0039 en 0040 horen bij G1 en lopen bij de upgrade. Na die migraties start een oudere serverversie niet meer op deze database. Terug kan alleen met de back-up van vóór de upgrade ([terugzetten](pleya-server-operator-backup.md)).

Transport, argumenten en antwoordgrenzen staan in [het MCP-protocolhoofdstuk](pleya-protocol-mcp.md). Bewaar server- en clientacceptatie los van de lokale ontwikkelproeven.
