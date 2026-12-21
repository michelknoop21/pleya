# Pleya Server-inlog blijft staan (app-deel)

Roadmap: C-05. Register: `FOLLOWUP-1220-PLEYAAUTH` in `docs/tvos-fysieke-correctieronde.md`.
Unified impact: geen bronpad; alleen de sessie van een Pleya Server-verbinding.

## Melding

Michel moet op de Apple TV en de iPhone steeds opnieuw inloggen bij Pleya Server (20 december
2026). Log `es123` (Apple TV, build 470) toont bij elke start `POST /auth/refresh → 401`. Log
`4uksm` (iPhone, build 468) toont twee keer een 302 op dezelfde aanroep.

## Oorzaak uit de code

De server wisselt het refreshtoken bij elk gebruik en trekt de inlog in als een al gewisseld token
terugkomt buiten 2 minuten (DEC-117). Drie paden in de app boden zo'n token aan:

1. Een herbinding bouwde een nieuwe sessie uit de databasekopie; de vervangen client kon blijven
   verversen. Twee houders van één keten.
2. De manager slikte een mislukte opslag van het gewisselde token in, waarna het nieuwe token in
   gebruik was en het oude op schijf stond.
3. Een verversing zonder antwoord werd pas bij de volgende start herhaald.

Welke van de drie Michel raakte is niet bewezen: de serverlog noemt geen sessie of reden.

## Wijzigingen

- `lib/services/multi_server_manager.dart`: één `PleyaServerSession` per verbinding over
  herbindingen heen; een eenmalig verzoek voor een niet-actief profiel loopt op die sessie;
  opslagfouten gaan door naar de sessie; verwijderen en uitloggen sluiten de sessie; een gebonden
  sessie schrijft alleen naar een bestaande rij.
- `lib/services/pleya_server_session.dart`: `rebind`, `isClosed`; een gesloten sessie ververst en
  schrijft niet; een verloren antwoord wordt direct herhaald (1 s, 4 s, budget 20 s); na een
  mislukte opslag wordt alleen opnieuw geschreven, niet opnieuw gewisseld.
- `lib/services/pleya_server_client.dart`: een client sluit alleen een sessie die van hem is.
- `lib/services/pleya_server_auth_service.dart`: een doorverwijzing logt de host.
- `lib/screens/tv/sections/tv_servers_page.dart`, `lib/screens/settings/add_pleya_server_screen.dart`:
  Opnieuw aanmelden vanuit het statusvenster, met server en account ingevuld, alleen op de rij
  van het gebonden account.

## Review

Aanvalsgerichte review van `5f982f2` door een aparte zetel: geen Critical. Verwerkt in de tweede
commit, elk met een test die zonder de fix faalt:

- I1: sessies overleefden uitloggen en konden een rij terugschrijven. Nu sluit uitloggen ze en
  schrijft een gebonden sessie alleen naar een bestaande rij.
- I2: een falende opslag wisselde bij elke aanroep opnieuw. Nu wordt alleen het schrijven herhaald.
- I3: een eenmalig verzoek bouwde een tweede sessie naast een geparkeerde. Nu deelt het de sessie.
- I4: de knop stond op elke rij met dezelfde server. Nu alleen op het gebonden account.
- I5: ontbrekend Verify-bewijs staat nu expliciet in het register.
- M1 (klok terug), M2 (aanmelding tijdens een lopende verversing), M5 (sluiten tijdens het
  antwoord), M6 (registerrij): opgelost. M3 en M7: tests toegevoegd voor 5xx en het tijdsbudget.
- Niet gedaan: M4 (authservice ligt vast bij de eerste binding; geen gedrag in productie) en de
  ontbrekende tests voor Menu op het venster.

Herreview van de fixcommit door een nieuwe zetel: geen Critical, geen Important, zeven Minor.
Verwerkt: een aanmelding tijdens een lopende verversing beantwoordt die verversing nu met het
nieuwe token (R1); een eenmalig verzoek geeft een nieuwere aanmelding door aan de sessie (R2); de
test voor uitloggen loopt via `clearAllConnections` (R6). Niet gedaan: op de Apple TV leest een
tweede account op een afgewezen server als Offline (R5).

## Bewijs

- `flutter test test/pleya_server test/profiles test/services/connection_ownership_test.dart
  test/screens/tv/sections test/providers`: 1604 geslaagd, 3 overgeslagen (bestaand).
- Nieuw: `pleya_server_rebind_test.dart` (9), tien in `pleya_server_auth_test.dart`, drie in
  `tv_servers_page_test.dart`.
- Negatieve controles, eerste commit: zonder gedeelde sessie falen 3 herbindtests; met ingeslikte
  opslagfout faalt 1; zonder herhaling en zonder sluitcontrole falen 3; zonder knop faalt de
  TV-test. Tweede commit: I1 (2x), I2, I3, I4, M1 en M2 falen elk op hun eigen test. Derde: R1, R2, R6.
- `scripts/ci_checks.sh`: alles groen behalve native formatting (`swift-format` ontbreekt in de
  cloud; geen native bestanden gewijzigd).

## Niet bewezen

- Dat de inlog een nacht slaap overleeft: vraagt een build op de toestellen.
- Pleya Verify en schermbeelden van het TV-venster: geen tvOS-simulator in de cloud. Het scenario
  moet op de Mac nog gedraaid worden.

## Zorgen

- Zolang de opslag faalt geeft de sessie geen token uit; een herstart later dan 2 minuten na de
  wissel kost dan nog steeds de inlog. Dat is de bedoeling, de server kent het nieuwe token al.

- Een slaapstand van langer dan 2 minuten midden in een verversing kost nog steeds de inlog tot
  de server een herhaling met bewijs accepteert (apart werk, vraagt een protocolvenster).
- De gedeelde sessie verandert wanneer een afwijzing wordt opgeheven: nu bij elke herbinding, wat
  gelijk is aan het oude gedrag van een nieuwe sessie per herbinding.
