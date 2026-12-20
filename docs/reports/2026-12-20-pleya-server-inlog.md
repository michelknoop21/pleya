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
  herbindingen heen; een kortlevende client start vanaf het token van die sessie; opslagfouten
  gaan door naar de sessie; verwijderen sluit de sessie.
- `lib/services/pleya_server_session.dart`: `rebind`, `adoptRotation`, `isClosed`; een gesloten
  sessie ververst niet; een verloren antwoord wordt direct herhaald (1 s, 4 s, budget 20 s).
- `lib/services/pleya_server_client.dart`: een client sluit alleen een sessie die van hem is.
- `lib/services/pleya_server_auth_service.dart`: een doorverwijzing logt de host.
- `lib/screens/tv/sections/tv_servers_page.dart`, `lib/screens/settings/add_pleya_server_screen.dart`:
  Opnieuw aanmelden vanuit het statusvenster, met server en account ingevuld.

## Bewijs

- `flutter test test/pleya_server test/profiles test/services/connection_ownership_test.dart
  test/screens/tv/sections`: 1034 geslaagd, 3 overgeslagen (bestaand).
- Nieuw: `pleya_server_rebind_test.dart` (6), vijf in `pleya_server_auth_test.dart`, twee in
  `tv_servers_page_test.dart`.
- Negatieve controles: zonder gedeelde sessie falen 3 herbindtests; met ingeslikte opslagfout
  faalt 1; zonder herhaling en zonder sluitcontrole falen 3; zonder knop faalt de TV-test.
- `scripts/ci_checks.sh`: alles groen behalve native formatting (`swift-format` ontbreekt in de
  cloud; geen native bestanden gewijzigd).

## Niet bewezen

- Dat de inlog een nacht slaap overleeft: vraagt een build op de toestellen.
- Pleya Verify en schermbeelden van het TV-venster: geen tvOS-simulator in de cloud.

## Zorgen

- Een slaapstand van langer dan 2 minuten midden in een verversing kost nog steeds de inlog tot
  de server een herhaling met bewijs accepteert (apart werk, vraagt een protocolvenster).
- De gedeelde sessie verandert wanneer een afwijzing wordt opgeheven: nu bij elke herbinding, wat
  gelijk is aan het oude gedrag van een nieuwe sessie per herbinding.
