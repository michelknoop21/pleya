# Een programma via MCP koppelen

Dit is lokale documentatie; er is geen NAS- of productievrijgave. De serverkant van het menselijke akkoord (G1) is gemerged in PR #738 op 22 december 2026: een agent bereidt een wijziging voor, een mens keurt haar goed. Het scherm in Pleya Web waarop je goedkeurt bestaat nog niet. Gebruik dit pakket daarom nog niet voor agentbeheer.

Roadmap C-05/S16. Gebruik dit na acceptatie en uitrol van de MCP-kandidaat. Het document bewijst geen bestaande NAS-uitrol van deze functionaliteit.

Open Beheer, Beveiliging, Agents en API-tokens. MCP staat na een upgrade standaard uit zolang de instelling nooit is opgeslagen. Kies MCP inschakelen. Het paneel leest daarna het actuele adres, het aantal tools en de toollijst van de server.

Maak een afzonderlijk API-token aan voor het programma. Kies uitsluitend alleen lezen. Een beheertoken kan wijzigingen voorbereiden, maar nooit goedkeuren. Accounts aanmaken, wachtwoorden zetten en tokens uitgeven kan geen enkel API-token. Het geheim is slechts eenmaal zichtbaar. Kopieer vervolgens de MCP-configuratie en vervang de placeholder `<API_TOKEN>` in de configuratie van het programma. De kopieerknop leest of kopieert geen bestaande sessiecredential.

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

Laat het programma eerst initialiseren en de tools opvragen. Begin met `listLibraries`: de lijst moet dezelfde bibliotheken tonen als het account achter het token. Een leestoken ziet alleen het beperkte leesregister en mag geen instelling wijzigen. Bij HTTP 429 wacht het programma volgens `Retry-After` voordat het opnieuw aanvraagt. Een bevestiging die de agent zelf invult telt niet als akkoord. Een API-token dat een beheeractie rechtstreeks via REST probeert, krijgt `403 operation.approval_required`.

Een ingetrokken token werkt ook niet meer voor volgende MCP-aanvragen. MCP uitschakelen sluit het transport voor nieuwe aanvragen; de gewone API blijft beschikbaar. De migraties 0039 en 0040 horen bij G1 en lopen bij de upgrade. Een oudere server kent de nieuwe instelling niet en biedt deze bediening niet aan.

Transport, argumenten en antwoordgrenzen staan in [het MCP-protocolhoofdstuk](pleya-protocol-mcp.md). Bewaar server- en clientacceptatie los van de lokale ontwikkelproeven.
