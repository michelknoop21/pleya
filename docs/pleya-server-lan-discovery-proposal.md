# Voorstel: Pleya Server vinden in het thuisnetwerk

Roadmap C-07/S27 (voorgestelde taak S27.2). Status: voorstel, nog geen vrijgave en nog geen
protocolvenster. Opdracht Michel, 22 december 2026: de app moet een draaiende Pleya Server in het
netwerk zelf vinden, zodat je er daarna op inlogt zonder een adres te typen.

Unified impact: alleen het toevoegen van een Pleya Server-bron. Plex, Jellyfin en lokale bronnen
veranderen niet; de unified bibliotheek merkt er niets van.

## 1. Wat er nu is

- Een Pleya Server toevoegen begint met een getypt adres. `_probe()` in
  `lib/screens/settings/add_pleya_server_screen.dart` vraagt daarna `GET /pleya/v1/info` op en gaat
  door naar de inlog. Op de Apple TV is dat adres typen met de afstandsbediening.
- Voor Jellyfin bestaat dit al: `lib/services/jellyfin_lan_discovery_service.dart` stuurt een
  UDP-broadcast en `add_jellyfin_screen.dart` toont de gevonden servers, met focus voor tv. De
  socketcode staat in `lib/utils/udp_broadcast_sockets.dart`.
- De server kan niet antwoorden op een broadcast. Hij draait in een eigen bridgenetwerk en de poort
  staat alleen op `127.0.0.1` van de NAS open (feiten F2 en F3 in
  [het LAN first-plan](plans/2026-11-12-lan-first/PLAN.md)). Een broadcast op het LAN komt de
  container niet in.
- Het LAN first-plan staat geen platte HTTP-route op het LAN toe. Detectie mag dus nooit een
  `http://`-adres opleveren.

## 2. Ontwerp

**De server antwoordt niet zelf.** Een klein hulpproces met hostnetwerk doet dat, naar het voorbeeld
van de sidecar voor het certificaat in het LAN first-plan. Het is dezelfde image met een
subcommando, zoals `healthcheck` in `cmd/pleya-server/main.go` dat al is. Het hulpproces heeft geen
toegang tot de database, de media of een geheim. Het kent twee dingen: de adressen uit de
configuratie en de `server.id`, die het via de loopbackpublicatie uit `GET /pleya/v1/info` leest.

**Het antwoord bevat alleen wat al publiek is.** Een `server.id` en een lijst `https`-adressen:

```json
{ "v": 1, "server_id": "0198f2a1-…", "urls": ["https://thuis.example:8443", "https://web.example"] }
```

Geen naam, geen versie, geen gebruikers, geen IP-adres. De app haalt de rest zelf op via
`GET /info` over HTTPS.

**De app vertrouwt het antwoord niet.** Het antwoord is een hint, net als de beacon van de
Companion Remote. Voor elk gevonden adres geldt, in deze volgorde:

1. een adres dat niet met `https://` begint wordt weggegooid;
2. de app vraagt `GET /info` op dat adres, met de gewone certificaatcontrole;
3. de `server.id` uit `/info` moet gelijk zijn aan die uit het antwoord, anders verdwijnt de regel;
4. pas daarna verschijnt de server in de lijst, en pas na een tik volgt de bestaande inlog.

Er gaat geen wachtwoord, token of cookie de deur uit voordat stap 3 geslaagd is.

**Het scherm.** "Pleya Server toevoegen" krijgt boven het adresveld een lijst "Gevonden in je
netwerk", met per server de hostnaam voluit. Het patroon en de tv-focus komen van het
Jellyfin-scherm. Het adresveld blijft. Vindt de app niets, dan ziet het scherm eruit als nu.

**Twee stappen.** Het antwoord draagt een lijst adressen, zodat detectie niet op de TLS-listener
hoeft te wachten:

- Stap A meldt het publieke adres (`PLEYA_SERVER_PUBLIC_URL`). De app vindt de server en verbindt
  via de tunnel, precies zoals na het typen van dat adres.
- Stap B voegt het LAN-adres toe zodra fase 1 en 2 van C-07 er zijn. De keuze tussen de twee is dan
  het werk van fase 3 (LAN eerst).

## 3. Het mechanisme is nog niet te kiezen

Er zijn twee manieren, en de repo kan niet beslissen welke werkt.

| | UDP-vraag en antwoord | DNS-SD (Bonjour) |
| --- | --- | --- |
| App | Bestaande code, zelfde vorm als Jellyfin | Nieuwe afhankelijkheid of eigen native code per platform, ook voor tvOS |
| Apple | iOS en tvOS vragen voor broadcast mogelijk een aparte toestemming van Apple; die staat niet in de entitlements van de app | Werkt met een regel in `Info.plist` |
| Server | Hulpproces luistert op één UDP-poort | Hulpproces meldt een dienst aan via mDNS |

De eerste is veel minder werk, maar valt of staat met één vraag: **vindt de huidige app op een echte
iPhone en een echte Apple TV een Jellyfin-server via "zoeken in netwerk"?** Zo ja, dan werkt
UDP-broadcast op die toestellen en kiezen we die. Zo nee, dan is Jellyfin-detectie daar ook stuk en
wordt het DNS-SD. Dat is een meting van een minuut per toestel, door Michel.

## 4. Beveiliging

Dreigingsmodel uit het LAN first-plan: andere toestellen en gasten op hetzelfde netwerk zijn niet te
vertrouwen.

| Dreiging | Maatregel | Wat overblijft |
| --- | --- | --- |
| Een toestel op het LAN doet zich voor als Pleya Server om een wachtwoord te vangen | De app toont de hostnaam voluit en eist een geldig certificaat. Een server waarvan de `server.id` al bij een bestaande verbinding hoort, krijgt het label "bekend" | **Bij een eerste keer toevoegen is er niets om mee te vergelijken.** Een aanvaller met een eigen domein en een geldig certificaat verschijnt als gewone regel in de lijst. Dat risico bestaat vandaag bij een getypt adres niet. Zie besluit D2 |
| Een gast leert het thuisadres | Het antwoord bevat alleen hostnamen, geen IP. Wie op het LAN zit kan poort en naam ook op andere manieren vinden | Het LAN first-plan houdt de LAN-naam bewust uit het publieke `/info`. Detectie geeft hem aan iedereen op het LAN. Zie besluit D3 |
| Een vervalst antwoord wijst naar `http://` of naar een andere server | Filter op `https`, en de `server.id` uit `/info` moet kloppen | Geen |
| Het hulpproces als versterker voor een aanval binnen het LAN | Antwoord is klein en vast van vorm, hooguit een paar per seconde per afzender, alleen naar privéadressen | Geen noemenswaardig |
| Het hulpproces als ingang tot de NAS | Geen geheimen, geen volumes, alleen-lezen bestandssysteem, één poort; ontleedt alleen een vaste vraag | Hostnetwerk is een ruimere stand dan de rest van de stack heeft. Zie besluit D4 |

Dit raakt de stap vóór de inlog. Volgens `AGENTS.md` krijgt de bouw daarom een eigen aanvalsgerichte
review, die minstens nagaat dat de app op geen enkel pad (ook niet bij een herhaalde poging) een
credential stuurt vóór de identiteitscontrole, en dat een `http://`-adres nergens doorheen komt.

## 5. Wat de repo niet kan beantwoorden

1. Of UDP-broadcast vanaf de app werkt op een echte iPhone en Apple TV (hoofdstuk 3).
2. Of Container Manager op de NAS een container met hostnetwerk toelaat, en of een broadcast die
   daar aankomt.
3. Of de DSM-firewall de gekozen poort doorlaat.

## 6. Plek in C-07

| Stap | Wat | Wacht op | Kan zonder NAS |
| --- | --- | --- | --- |
| 0 | De drie metingen hierboven en de besluiten D1 tot en met D5 | Michel | Nee |
| 1 | Protocoltekst: vraag en antwoord als nieuw onderdeel van hoofdstuk 5 van de specificatie, buiten OpenAPI | Een protocolvenster (D1) | Ja |
| 2 | Server: het hulpproces, een compose-laag en een regel in de operatordoc | Stap 1 | Ja, met een lokale Docker-stack |
| 3 | App: detectiedienst, de lijst op het toevoegscherm, tests en Pleya Verify met schermafdrukken | Stap 1; voor het scherm een akkoord op het ontwerp | Ja, met de fake server |
| 4 | Stap B: het LAN-adres erbij | Fase 1 en 2 van C-07 | Ja |
| 5 | Proef thuis: Apple TV en iPhone vinden de NAS | Uitrol op de NAS | Nee |

C-07 staat op "Gepland" en dit voorstel verandert dat niet. Stap 0 en 1 zijn spec-werk. Vanaf stap 2
geldt dezelfde WIP-regel als voor fase 1 van C-07.

**Tests, elk met een negatieve controle.**

- Server: een geldige vraag krijgt het vaste antwoord; een andere vraag krijgt niets; een
  `http://`-adres in de configuratie laat het hulpproces weigeren te starten; de limiet per afzender
  houdt.
- App: een antwoord met een `http://`-adres levert geen regel op; een fake server waarvan `/info`
  een andere `server.id` geeft levert geen regel op en krijgt geen `Authorization`; een bekende
  `server.id` krijgt het label; zonder antwoord blijft het scherm zoals nu.
- Pleya Verify: de lijst op telefoon en tv, met focus van de lijst naar het adresveld en terug.

## 7. Besluiten voor Michel

| # | Besluit | Aanbeveling |
| --- | --- | --- |
| D1 | Een protocolvenster voor detectie, als nieuwe taak S27.2 | Ja, smal en additief: één vraag, één antwoord, buiten OpenAPI |
| D2 | Het risico van een nagebootste server bij een eerste keer toevoegen | Aanvaarden met de hostnaam voluit in beeld. Het alternatief is een code die de server bij het opstarten in zijn log of beheerscherm toont en die de app vraagt; dat is veiliger, maar het haalt het gemak er grotendeels weer af |
| D3 | Mag iedereen op het LAN de LAN-naam leren | Ja. Wie de naam niet wil delen, zet detectie uit |
| D4 | Een hulpproces met hostnetwerk op de NAS | Ja, mits meting 2 slaagt. Het alternatief is de dienst door de NAS zelf laten aanmelden, buiten de repo en per NAS-merk anders |
| D5 | Detectie standaard aan of uit | Aan zodra de compose-laag gebruikt wordt, met één variabele om het uit te zetten |
| D6 | Stap A nu, of wachten op de TLS-listener | Stap A eerst: het levert het gemak meteen op en hangt niet aan de rest van C-07 |

## 8. Buiten scope

Detectie buiten het eigen netwerk, uitnodigingen en accounts (S26). Een server vinden die nog niet
is ingericht en hem vanuit de app instellen. Pleya Web: een browser kan geen broadcast sturen.
Detectie van Plex- of Jellyfin-servers verandert niet.

## 9. Registers

Dit voorstel voegt nog geen regel toe aan `docs/PLEYA-SERVER-MASTERLIST.md` of `docs/ROADMAP.md`.
Bij een akkoord op D1 komen de taak S27.2 en het venster in de masterlijst, en de verwijzing bij
C-07 in de roadmap, in dezelfde PR als het venster.
