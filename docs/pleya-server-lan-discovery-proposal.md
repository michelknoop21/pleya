# Voorstel: Pleya Server vinden in het thuisnetwerk

Roadmap C-07/S27 (voorgestelde taak S27.2). Status: voorstel en roadmapafwijking, nog niet
goedgekeurd; geen protocolvenster, geen registerregel, geen code. Opdracht Michel, 22 december 2026:
de app moet een draaiende Pleya Server in het netwerk zelf vinden, zodat je er daarna op inlogt
zonder een adres te typen.

Unified impact: alleen het toevoegen van een Pleya Server-bron. Plex, Jellyfin en lokale bronnen
veranderen niet; de unified bibliotheek merkt er niets van.

Een eerste versie van dit voorstel is door een onafhankelijke reviewstoel afgekeurd (twee gaten in
het dreigingsmodel, een onjuiste aanname over `PLEYA_SERVER_PUBLIC_URL`, geen afwijkingsvorm). Deze
versie verwerkt die bevindingen.

## 1. Roadmapafwijking

De zes onderdelen uit hoofdstuk 23.1 van `docs/pleya-server-architecture.md`:

1. **Oorspronkelijke aanname.** C-07 en S27.1 gaan ervan uit dat een toestel de server al kent. Het
   [LAN first-plan](plans/2026-11-12-lan-first/PLAN.md) regelt welke route een bekende server
   krijgt, niet hoe een toestel hem vindt.
2. **Nieuwe bevinding.** Michel wil dat de app de server zelf vindt. Op de Apple TV is een adres
   typen met de afstandsbediening de drempel.
3. **Waarom de roadmap niet meer klopt.** Detectie staat in geen werkpakket en in geen taak van S27.
4. **Voorgestelde wijziging.** Een nieuwe taak S27.2 onder C-07, met een eigen smal protocolvenster.
5. **Gevolgen voor later.** Het plan houdt de LAN-naam bewust achter authenticatie (dreigingstabel,
   rij "Lekken van het thuisadres"). Detectie geeft een adres aan iedereen op het LAN. Bij een
   akkoord moet die rij in het plan in dezelfde PR mee veranderen, en de maatregel "DNS bij voorkeur
   alleen lokaal" verliest waarde. De serverbouw (stap 2 hieronder) neemt de implementatieplek van
   de server/web-stroom; wat dan wacht legt Michel vast, zoals bij fase 1 van C-07.
6. **Wat vervalt.** Niets. Het adresveld blijft.

Dit wordt niet automatisch doorgevoerd. Zonder akkoord op D1 blijft het bij dit document.

## 2. Wat er nu is

- Een Pleya Server toevoegen begint met een getypt adres. `_probe()` in
  `lib/screens/settings/add_pleya_server_screen.dart` vraagt daarna `GET /pleya/v1/info` op en gaat
  door naar de inlog.
- Voor Jellyfin bestaat detectie al: `lib/services/jellyfin_lan_discovery_service.dart` stuurt een
  UDP-broadcast en `add_jellyfin_screen.dart` toont de gevonden servers, met focus voor tv.
- De server kan niet antwoorden op een broadcast. Hij draait in een eigen bridgenetwerk en de poort
  staat alleen op `127.0.0.1` van de NAS open (F2 en F3 in het plan).
- Het plan staat geen platte HTTP-route op het LAN toe. De app dwingt dat niet af:
  `NSAllowsArbitraryLoads` staat aan, en `normaliseBaseUrl` plakt `http://` voor een adres zonder
  schema (`lib/services/pleya_server_auth_service.dart:62`). De `https`-eis moet dus in de
  detectiecode zelf staan.

## 3. Ontwerp

**Een hulpproces antwoordt, niet de server.** Het is een eigen, minimale binary in een eigen image:
geen serverbinary, geen ffmpeg, geen shell. Het ontleedt één vaste vraag en stuurt één vast
antwoord. Het doet zelf geen enkele netwerkaanvraag.

**Alles wat het meldt, heeft de beheerder er zelf in gezet.** Twee variabelen:
`PLEYA_SERVER_DISCOVERY_URLS` (alleen `https`, geen IP-adres, hooguit twee) en de `server.id`. De
compose-laag wordt alleen toegevoegd als de eerste gezet is, zoals `deploy-nas.sh` dat voor
`compose.hwaccel.yaml` doet. Detectie staat dus uit tot de beheerder een adres kiest om te melden.
`PLEYA_SERVER_PUBLIC_URL` wordt niet gebruikt: dat veld is alleen voor beheerders zichtbaar in
`GET /server`, mag `http` en een privéadres zijn, en kan via `PATCH /settings` afwijken van de
omgeving.

```json
{ "v": 1, "server_id": "0198f2a1-…", "urls": ["https://thuis.example:8443"] }
```

**De app vertrouwt het antwoord niet.** Per antwoord, in deze volgorde:

1. hooguit twee adressen per antwoord en hooguit vijf servers per zoekronde; de rest valt weg;
2. een adres dat niet met `https://` begint valt weg, zonder de helper die `http://` aanvult;
3. de app vraagt `GET /info` op dat adres, met de gewone certificaatcontrole en **zonder redirects
   te volgen**. Een redirect telt als mislukt;
4. de `server.id` uit `/info` moet gelijk zijn aan die uit het antwoord;
5. dan verschijnt de regel, met het adres waarop stap 3 slaagde.

Na een tik gaat de inlog naar exact dat adres, opnieuw zonder redirects, en vergelijkt hij de
`server.id` nog een keer voordat er een wachtwoord of passkey de deur uit gaat. De bestaande `login`
doet die vergelijking niet (`pleya_server_auth_service.dart:149-150`); dit is nieuw gedrag op het
detectiepad.

**Wat de controle bewijst, en wat niet.** De `server.id` staat in het publieke `/info`. De
vergelijking bewijst alleen dat het antwoord en `/info` van dezelfde afzender komen, niet dat het de
server is die je bedoelt. Er komt daarom **geen** label "bekend" op basis van de id. Alleen een regel
waarvan het adres letterlijk gelijk is aan een opgeslagen verbinding krijgt "al toegevoegd".

**Het scherm.** "Pleya Server toevoegen" krijgt boven het adresveld een lijst "Gevonden in je
netwerk", hooguit vijf regels, zodat het adresveld op tv bereikbaar blijft. Elke regel toont de
hostnaam voluit in ASCII (punycode, nooit de Unicode-weergave). Vindt de app niets, dan is het
scherm zoals nu.

## 4. Het mechanisme is nog niet te kiezen

| | UDP-vraag en antwoord | DNS-SD (Bonjour) |
| --- | --- | --- |
| App | Bestaande code, zelfde vorm als Jellyfin | Nieuwe afhankelijkheid of eigen native code per platform, ook voor tvOS |
| Apple | Onbekend. De multicast-toestemming staat niet in de entitlements. De Companion Remote-code zegt zelf dat de uitgaande broadcast van de telefoon "may be unavailable" (`lib/services/companion_remote/lan_discovery_service.dart:138`) | Onbekend. Vraagt sleutels in `Info.plist` op elk platform; `NSBonjourServices` staat nergens, en tvOS mist ook `NSLocalNetworkUsageDescription`. Geen toestelbewijs |
| Server | Hulpproces luistert op één UDP-poort | Hulpproces meldt een dienst aan; of dat naast de eigen Bonjour-dienst van DSM op poort 5353 kan, is onbekend |

Een meting helpt, maar beslist maar één kant op. Vindt de huidige TestFlight-build op een echte
iPhone en Apple TV een Jellyfin-server via zoeken in het netwerk, dan werkt UDP-broadcast daar en is
dat de goedkope weg. Vindt hij niets, dan zegt dat nog weinig: het kan ook de toestemming voor het
lokale netwerk zijn, de router, of het buildtype. Dan volgt eerst een gerichte proef per oorzaak.

## 5. Beveiliging

Dreigingsmodel uit het plan: andere toestellen en gasten op hetzelfde netwerk zijn niet te
vertrouwen.

| Dreiging | Maatregel | Wat overblijft |
| --- | --- | --- |
| Een toestel op het LAN doet zich voor als Pleya Server om een wachtwoord te vangen | Geldig certificaat vereist, hostnaam voluit in beeld, geen vertrouwenslabel | **Dit blijft.** Een aanvaller met een eigen domein en certificaat verschijnt als gewone regel, ook met de `server.id` van de echte server. Bij een getypt adres bestaat dit risico niet. Besluit D2 |
| Een vervalst antwoord met een ander adres | Zelfde als hierboven: het komt door als het een eigen geldig `https`-adres is | Zelfde restrisico |
| Een `https`-adres dat doorstuurt naar `http://` of een andere host | Geen redirects op het detectie- en inlogpad | Geen, mits de review bevestigt dat geen pad ze volgt |
| Het adres wijst tussen lijst en tik naar een andere server | Tweede id-vergelijking vlak voor het credential | Een server die dezelfde id nabootst: zie de eerste rij |
| De app als werktuig: een toestel laat elke open Pleya-app aanvragen doen naar willekeurige hosts | Hooguit vijf servers en twee adressen per ronde, één `GET /info` per adres, vaste tijdslimiet | Tien aanvragen per zoekronde naar door de aanvaller gekozen `https`-hosts |
| Een gast leert het adres | Alleen wat de beheerder zelf in de variabele zette, geen IP | Bij een lokale DNS-regel (B2 in het plan) is de naam zonder detectie niet op te vragen. Detectie geeft hem prijs. Besluit D3 |
| Het hulpproces als ingang tot de NAS | Eigen minimale image, geen root, alleen-lezen, geen volumes, geen uitgaande aanvragen | **Hostnetwerk geeft de loopback van de NAS**: de platte API op `127.0.0.1:8832` en de relay op `127.0.0.1:8831`. Verkeer via die loopback komt bij de server binnen als vertrouwde proxy (plan 1.4). Een fout in de ontleder geeft een aanvaller dus een positie die zijn eigen `X-Forwarded-For` kiest. Besluit D4 |
| Het hulpproces als versterker | Vast klein antwoord, limiet per afzender, alleen naar privéadressen | Geen noemenswaardig |

De bouw krijgt een eigen aanvalsgerichte review (`AGENTS.md`: authenticatie). Die gaat minstens na:
geen credential vóór de tweede id-vergelijking, op geen enkel pad en bij geen herhaalde poging; geen
redirect gevolgd; geen `http://`-adres door de filter, ook niet via `normaliseBaseUrl`; de limieten
in de app; en dat het hulpproces niets anders doet dan antwoorden.

## 6. Wat de repo niet kan beantwoorden

1. Of UDP-broadcast of Bonjour vanaf de app werkt op een echte iPhone en Apple TV (hoofdstuk 4).
2. Of Container Manager een container met hostnetwerk toelaat en of een broadcast daar aankomt.
3. Of een eigen LAN-adres voor het hulpproces (macvlan of ipvlan) op de NAS kan. Dat zou de loopback
   van de NAS buiten bereik houden en D4 grotendeels oplossen.
4. Of de DSM-firewall de poort doorlaat, en bij DNS-SD of poort 5353 te delen is met DSM.

## 7. Stappen

| Stap | Wat | Wacht op | Kan zonder NAS |
| --- | --- | --- | --- |
| 0 | De metingen uit hoofdstuk 6 en de besluiten D1 tot en met D5 | Michel | Nee |
| 1 | Protocoltekst: vraag en antwoord in hoofdstuk 5 van de specificatie, buiten OpenAPI; taak S27.2 en het venster in de masterlijst; de gewijzigde rij in het plan | D1 | Ja |
| 2 | Server: het hulpproces, een compose-laag en de operatordoc | Stap 1, en de implementatieplek (hoofdstuk 1, punt 5) | Ja, met een lokale Docker-stack |
| 3 | App: detectiedienst, de lijst op het toevoegscherm, tests en Pleya Verify met schermafdrukken | Stap 1; voor het scherm een akkoord op het ontwerp | Ja, met de fake server |
| 4 | Proef thuis: Apple TV en iPhone vinden de NAS | Uitrol op de NAS | Nee |

Het hulpproces meldt wat de beheerder invult. Vandaag is dat het tunneladres; na fase 1 van C-07 kan
de LAN-naam erbij. Welk adres de app kiest als er twee zijn, is het werk van fase 3 (`baseUrls`) en
valt buiten dit voorstel: tot dan toont en gebruikt de app het eerste adres dat de controle haalt.

**Tests, elk met een negatieve controle.**

- Server: een geldige vraag krijgt het vaste antwoord, een andere niets; een `http://`-adres of een
  IP-adres in de variabele laat het hulpproces weigeren te starten; de limiet per afzender houdt.
- App: een `http://`-adres levert geen regel op; een adres dat doorstuurt levert geen regel op; een
  fake server met een andere `server.id` levert geen regel op en krijgt geen `Authorization`; wisselt
  de id tussen lijst en tik, dan gaat er geen credential uit; een zesde server en een derde adres
  vallen weg; een nagebootste id krijgt geen label.
- Pleya Verify: de lijst op telefoon en tv, met focus van de lijst naar het adresveld en terug.

## 8. Besluiten voor Michel

| # | Besluit | Aanbeveling |
| --- | --- | --- |
| D1 | De roadmapafwijking uit hoofdstuk 1: taak S27.2 en een smal, additief protocolvenster | Ja |
| D2 | Het risico van een nagebootste server | Dit is de kern. Aanvaarden met de hostnaam voluit in beeld, of een code die de server in zijn beheerscherm toont en die de app vraagt. De code sluit het risico, maar haalt het gemak er grotendeels weer af |
| D3 | Mag iedereen op het LAN het gemelde adres leren | Ja voor het tunneladres, dat al publiek is. Voor de LAN-naam pas beslissen als die er is |
| D4 | Een hulpproces met hostnetwerk op de NAS | Alleen als meting 3 uitwijst dat een eigen LAN-adres niet kan. Anders die weg |
| D5 | Begin met het tunneladres, of wachten op de TLS-listener | Beginnen: het levert het gemak op en wacht niet op fase 1 |

Detectie staat standaard uit: zonder `PLEYA_SERVER_DISCOVERY_URLS` draait het hulpproces niet.

## 9. Buiten scope

Detectie buiten het eigen netwerk, uitnodigingen en accounts (S26). Een nog niet ingerichte server
vinden en vanuit de app instellen. Pleya Web. Detectie van Plex- of Jellyfin-servers.
