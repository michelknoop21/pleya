# Voorstel: Pleya Server vinden in het thuisnetwerk

Roadmap C-07/S27 (voorgestelde taak S27.2). Status: voorstel en roadmapafwijking, nog niet
goedgekeurd; geen protocolvenster, geen registerregel, geen code. Opdracht Michel, 22 december 2026:
de app moet een draaiende Pleya Server in het netwerk zelf vinden, zodat je er daarna op inlogt
zonder een adres te typen.

Unified impact: alleen het toevoegen van een Pleya Server-bron. Plex, Jellyfin en lokale bronnen
veranderen niet; de unified bibliotheek merkt er niets van.

Dit voorstel is drie keer door een onafhankelijke reviewstoel gelezen. De eerste versie had gaten
in het dreigingsmodel en geen afwijkingsvorm. De tweede liet een gevonden regel een bestaande
verbinding overschrijven en hield het setup-pad open. De derde beloofde bij besluit D2 meer
bescherming dan het ontwerp levert. Deze versie verwerkt alle drie de rondes.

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
   alleen lokaal" verliest waarde. Die planwijziging geldt alleen als D3 de LAN-naam toestaat; meldt
   het hulpproces alleen het tunneladres, dan blijft de rij zoals hij is. De serverbouw (stap 2)
   neemt de implementatieplek van de server/web-stroom en de appbouw (stap 3) die van de app-stroom,
   de primaire stroom met één implementatie tegelijk. Wat in beide stromen wacht legt Michel vast
   bij de start van die stap (D6).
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

**De app vertrouwt het antwoord niet.** Per zoekronde, in deze volgorde:

1. Een adres wordt ontleed en opnieuw opgebouwd uit precies drie delen: schema `https`, een
   hostnaam (geen IP-adres) en een optionele poort. Gebruikersnaam, pad, query of fragment: het
   adres valt weg. De helper die `http://` aanvult wordt niet gebruikt.
2. De app verzamelt antwoorden gedurende een vast venster van twee seconden en telt daarna.
   Hooguit twee adressen per antwoord. Kwamen er meer dan vijf verschillende servers binnen, dan
   toont de app er **geen** en vraagt hij het adres te typen. Een toestel dat de lijst volgooit of
   sneller antwoordt dan de NAS kan de echte server zo niet verdringen.
3. De app vraagt `GET /info` op het adres, met de gewone certificaatcontrole, een limiet van twee
   seconden en **zonder redirects te volgen**. Een redirect telt als mislukt.
4. De `server.id` uit `/info` moet gelijk zijn aan die uit het antwoord.
5. Meldt `/info` dat de server nog ingericht moet worden (`setup_required`), dan valt de regel weg.
   Het detectiepad toont nooit het setup-formulier en stuurt nooit een setup-code, ook niet als
   `setup_required` pas na de tik opduikt.
6. Adressen worden vergeleken als genormaliseerde origin (kleine letters, standaardpoort weggelaten),
   aan beide kanten: het gevonden adres en het opgeslagen adres van elke verbinding.
   - Is één van de adressen uit het antwoord gelijk aan een opgeslagen verbinding, dan staat er "al
     toegevoegd" en volgt er geen melding, ook als het antwoord daarnaast een tweede adres noemt.
   - Hoort de `server.id` bij een opgeslagen verbinding en is geen van de adressen gelijk, dan valt
     de regel weg. De app zegt neutraal dat deze server op een ander adres is gevonden dan de
     opgeslagen verbinding, en dat je het adres zelf kunt typen als de server verhuisd is. Dit
     gebeurt ook bij een echte adreswissel; het is een rem, geen bewijs van nabootsing.
   - Dragen twee antwoorden dezelfde `server.id` zonder gedeeld adres, dan vallen beide weg, met
     dezelfde neutrale melding.
7. Wat overblijft verschijnt, met het adres uit stap 1.

Na een tik gaat de inlog naar exact dat adres, zonder redirects op enige aanvraag van dat pad, en
vergelijkt hij de `server.id` nog een keer voordat het wachtwoord de deur uit gaat. De bestaande
`login` doet die vergelijking niet (`pleya_server_auth_service.dart:149-150`) en de bestaande `post`
kan redirects niet uitzetten; beide zijn nieuw werk. **Het detectiepad overschrijft nooit een
bestaande verbinding.** Een verbinding heeft als sleutel `pleyaServer.<serverId>.<userId>` en wordt
met `upsert` opgeslagen; zonder deze regel zou een inlog via een nagebootst adres het adres van de
echte verbinding blijvend vervangen.

**Wat de controle bewijst, en wat niet.** De `server.id` staat in het publieke `/info`. De
vergelijking bewijst alleen dat het antwoord en `/info` van dezelfde afzender komen, niet dat het de
server is die je bedoelt. Er komt daarom geen label "bekend" op basis van de id.

**Het scherm.** "Pleya Server toevoegen" krijgt boven het adresveld een lijst "Gevonden in je
netwerk", hooguit vijf regels, zodat het adresveld op tv bereikbaar blijft. Elke regel toont de
hostnaam voluit in ASCII (punycode, nooit de Unicode-weergave), uit het ontlede adres en niet uit de
ruwe tekst. Vindt de app niets, dan is het scherm zoals nu. Eén zoekronde per keer dat het scherm
opent, plus een knop om opnieuw te zoeken. Of de eerste ronde vanzelf start, zoals bij Jellyfin, of
pas na een tik, is besluit D7.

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
| Een toestel op het LAN doet zich voor als Pleya Server en geeft de inlog door aan de echte | Geldig certificaat vereist, hostnaam voluit in beeld, geen vertrouwenslabel | **Dit blijft.** Een aanvaller met een eigen domein en certificaat verschijnt als gewone regel, vangt het wachtwoord en kan het verkeer van die nieuwe verbinding blijvend meelezen. Bij een getypt adres bestaat dit risico niet. Besluit D2 |
| Hetzelfde, op een toestel waar de server al is toegevoegd | Stap 6 en de regel dat het detectiepad geen verbinding overschrijft | De bestaande verbinding houdt haar adres. Meer niet: de aanvaller kiest zijn `server.id` zelf, dus met een eigen id verschijnt hij als gewone regel en geldt het wachtwoordrisico uit de rij hierboven ook hier |
| Een nepserver vraagt om de setup-code van een verse installatie en wordt daarmee eigenaar van de echte | Stap 5: geen regel en geen setup-formulier bij `setup_required` | Geen op het detectiepad. Bij een getypt adres verandert niets |
| Een adres met een gekozen pad, gebruikersnaam of IP | Stap 1: alleen schema, hostnaam en poort | Geen |
| Een `https`-adres dat doorstuurt naar `http://` of een andere host | Geen redirects op het detectie- en inlogpad | Geen, mits de review bevestigt dat geen pad ze volgt |
| Het adres wijst tussen lijst en tik naar een andere server | Tweede id-vergelijking vlak voor het wachtwoord | De vergelijking en de inlog zijn twee aanvragen; een server die dezelfde id nabootst valt onder de eerste rij |
| De echte server uit de lijst verdringen | Stap 2: een vast venster, en bij meer dan vijf servers toont de app niets | De aanvaller kan detectie uitschakelen: met zes antwoorden, of met één antwoord dat de `server.id` van de echte server draagt (stap 6). Dan typ je het adres, zoals nu |
| De app als werktuig voor aanvragen naar willekeurige hosts | Hooguit tien `GET /pleya/v1/info` per zoekronde, elk twee seconden, één ronde per schermopening | Tien aanvragen naar door de aanvaller gekozen hostnamen, met een vast pad |
| Een gast leert het adres | Alleen wat de beheerder zelf in de variabele zette | Een hostnaam met een publiek certificaat staat al in de openbare certificaatlogs. Wat detectie prijsgeeft is dat deze naam bij dit netwerk hoort. Besluit D3 |
| Het hulpproces als ingang tot de NAS | Eigen minimale image, geen root, alleen-lezen, geen volumes, geen uitgaande aanvragen | **Hostnetwerk geeft de loopback van de NAS**: de loopbackpublicaties van de API en de relay (standaard poort 8832 en 8831). Verkeer via die loopback komt bij de server binnen als vertrouwde proxy (plan 1.4). Een fout in de ontleder geeft een aanvaller dus een positie die zijn eigen `X-Forwarded-For` kiest. Besluit D4 |
| Het hulpproces als versterker | Vast klein antwoord, limiet per afzender, alleen naar privéadressen | Geen noemenswaardig |

De bouw krijgt een eigen aanvalsgerichte review (`AGENTS.md`: authenticatie). Die gaat minstens na:
geen credential vóór de tweede id-vergelijking, op geen enkel pad en bij geen herhaalde poging; geen
redirect gevolgd, ook niet door de aanvragen direct na de inlog die een Bearer-token dragen
(`_fetchCurrentUser` en `fetchServerDetail`); geen adres door de filter dat meer is dan schema,
hostnaam en poort; geen bestaande verbinding overschreven; geen `POST /auth/setup` vanaf het
detectiepad; de limieten in de app; en dat het hulpproces niets anders doet dan antwoorden.

## 6. Wat de repo niet kan beantwoorden

1. Of UDP-broadcast of Bonjour vanaf de app werkt op een echte iPhone, Apple TV en een
   Android-toestel (hoofdstuk 4).
2. Of Container Manager een container met hostnetwerk toelaat en of een broadcast daar aankomt. En
   of een gewone bridgecontainer met een gepubliceerde UDP-poort de broadcast ook ontvangt; dat zou
   hostnetwerk overbodig maken.
3. Of een eigen LAN-adres voor het hulpproces (macvlan of ipvlan) op de NAS kan. Dat zou de loopback
   van de NAS buiten bereik houden en D4 grotendeels oplossen.
4. Of de DSM-firewall de poort doorlaat, en bij DNS-SD of poort 5353 te delen is met DSM.

## 7. Stappen

| Stap | Wat | Wacht op | Kan zonder NAS |
| --- | --- | --- | --- |
| 0 | De metingen uit hoofdstuk 6 en de besluiten D1 tot en met D7 | Michel | Nee |
| 1 | Protocoltekst: vraag en antwoord in hoofdstuk 5 van de specificatie, buiten OpenAPI; taak S27.2 en het venster in de masterlijst; de gewijzigde rij in het plan alleen als D3 de LAN-naam toestaat | D1 | Ja |
| 2 | Server: het hulpproces, een compose-laag en de operatordoc | Stap 1, en de plek in de server/web-stroom (D6) | Ja, met een lokale Docker-stack |
| 3 | App: detectiedienst, de lijst op het toevoegscherm, tests en Pleya Verify met schermafdrukken | Stap 1, de plek in de app-stroom (D6) en een akkoord op het schermontwerp (D7) | Ja, met de fake server |
| 4 | Proef thuis: Apple TV en iPhone vinden de NAS | Uitrol op de NAS | Nee |

De beheerder vult ook de `server.id` in. Die verandert als de database opnieuw wordt opgezet; de
app keurt de regel dan af (stap 4) en de server verdwijnt zonder melding uit de lijst. De
operatordoc waarschuwt daarvoor en het hulpproces logt bij het starten welke id het meldt. Dezelfde
doc zegt wat er bij een adreswissel gebeurt: toestellen met de oude verbinding zien de server niet
in de lijst en krijgen de melding uit stap 6, en de gebruiker typt het nieuwe adres.

Het hulpproces meldt wat de beheerder invult. Vandaag is dat het tunneladres; na fase 1 van C-07 kan
de LAN-naam erbij. Welk adres de app kiest als er twee zijn, is het werk van fase 3 (`baseUrls`) en
valt buiten dit voorstel: tot dan toont en gebruikt de app het eerste adres dat de controle haalt.

**Tests, elk met een negatieve controle.**

- Server: een geldige vraag krijgt het vaste antwoord, een andere niets; een `http://`-adres of een
  IP-adres in de variabele laat het hulpproces weigeren te starten; de limiet per afzender houdt.
- App: een `http://`-adres, een IP-adres en een adres met pad, query of gebruikersnaam leveren geen
  regel op; een adres dat doorstuurt levert geen regel op; een fake server met een andere
  `server.id` levert geen regel op en krijgt geen `Authorization`; wisselt de id tussen lijst en
  tik, dan gaat er geen wachtwoord uit; bij zes servers is de lijst leeg; een derde adres valt weg;
  een server met `setup_required` levert geen regel op en er gaat geen `POST /auth/setup` uit;
  wisselt `setup_required` tussen lijst en tik, dan komt er geen formulier en geen
  `POST /auth/setup`; een opgeslagen `https://Thuis.example` en een gevonden `https://thuis.example`
  geven "al toegevoegd" en geen melding; een antwoord met het opgeslagen adres en een tweede adres
  geeft "al toegevoegd"; een
  bekende `server.id` op een ander adres levert de melding op en geen regel, en de opgeslagen
  verbinding houdt haar adres; twee antwoorden met dezelfde id vallen beide weg.
- Pleya Verify: de lijst op telefoon en tv, met focus van de lijst naar het adresveld en terug.

## 8. Besluiten voor Michel

| # | Besluit | Aanbeveling |
| --- | --- | --- |
| D1 | De roadmapafwijking uit hoofdstuk 1: taak S27.2 en een smal, additief protocolvenster | Ja |
| D2 | Het risico van een nagebootste server bij een eerste keer toevoegen | Dit is de kern. De maatregelen in dit voorstel voorkomen dat een bestaande verbinding wordt overgenomen. Ze voorkomen niet dat iemand een nagebootste regel aantikt en daar zijn wachtwoord typt, ook niet op een toestel waar de server al staat. Dat hangt af van of je de hostnaam herkent. Een koppelcode helpt alleen als hij aan de verbinding zelf gebonden is, anders geeft een nepserver hem gewoon door; zo'n koppeling is hier niet ontworpen en zou een eigen voorstel vragen. De keuze is dus: aanvaarden, of detectie niet bouwen |
| D3 | Mag iedereen op het LAN het gemelde adres leren | Ja voor het tunneladres. Voor de LAN-naam pas beslissen als die er is; tot dan verandert het plan niet |
| D4 | Een hulpproces met hostnetwerk op de NAS | Alleen als de metingen uitwijzen dat een bridgecontainer met een UDP-poort en een eigen LAN-adres allebei niet kunnen |
| D5 | Begin met het tunneladres, of wachten op de TLS-listener | Beginnen: het wacht niet op fase 1 |
| D6 | Wat wacht er in de server/web-stroom en in de app-stroom als stap 2 en 3 starten | Vast te leggen bij de start van elke stap, zoals bij fase 1 van C-07 |
| D7 | Het schermontwerp: of de eerste zoekronde vanzelf start, en of een regel "al toegevoegd" te tikken is (een tweede gebruiker op hetzelfde toestel moet anders typen) | Vanzelf starten, zoals het Jellyfin-scherm doet; dat roept op iOS wel de vraag om toegang tot het lokale netwerk op bij het openen. "Al toegevoegd" wel tikbaar, naar het opgeslagen adres |

Detectie staat standaard uit: zonder `PLEYA_SERVER_DISCOVERY_URLS` draait het hulpproces niet.

## 9. Buiten scope

Detectie buiten het eigen netwerk, uitnodigingen en accounts (S26). Een nog niet ingerichte server
vinden en vanuit de app instellen. Pleya Web. Detectie van Plex- of Jellyfin-servers.
