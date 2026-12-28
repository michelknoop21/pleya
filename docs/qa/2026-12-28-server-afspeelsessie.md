# Serverronde afspeelsessie, 28 december 2026

**Open, wacht op Michel:** gestopt bij browserpunt 3. Na `EINDE VAN DE PROMPT` stond geen losse akkoordregel: **nee**, vóór de ronde vastgelegd. Productie alleen gelezen, niet gewijzigd. Eerst volledige browserproef, terugweg, verse nachtback-up (schema 42, maximaal 24 uur oud), hersteltest 42→42 en afzonderlijk akkoord.

**Geautomatiseerd getest.** Vaste SHA `1fb227087baaed627cd1f70a192ac8b1edf1e71d`. Vereiste pushchecks groen: Sanity 52204322356, Server/Web 52204322487, Verify 52204322352. #841, #878, #889, #897 aanwezig; #893 één test, #892 één README. Hoogste migratie 0042. Test in bestaande private opstelling; twee alleen-lezen lokale mediakoppelingen, 785 mappen, 0 leesfouten, conservatieve bovengrens 1.570/8.192 bewakingen (19,2%). Oude image en drie composebestanden bewaard. Testuitrol 10:21 CET: readyz 200, healthy, unless-stopped, 0 herstarts. Keten 24 groen, 0 rood, `KETEN: alles groen`. `stream_session_end` waar, manifest en service worker beide HTTP 200.

| Meting | Schema / gebruikers / bibliotheken / items / kijkstatussen / hoofdtitels | Grens |
| --- | --- | --- |
| Test voor en direct na uitrol | 42 / 1 / 3 / 6.909 / 1 / 318 | 8 |
| Test na 15 minuten | 42 / 1 / 3 / 6.911 / 1 / 319 | 8 |
| Test na browserproef | 42 / 1 / 3 / 6.911 / 4 / 319 | 8 |
| Productie voor en na, alleen gelezen | 42 / 2 / 2 / 6.904 / 41 / 313 | 8 |

Drie startup-scans voegden twee items en één hoofdtitel toe; browserproef drie kijkstatussen. Geen verlies of nieuwe upgrade-back-up. Test scaninterval 0 zonder overrides, vóór en na; 0 bewakingsregels, 0 terugvalwaarschuwingen, 0 foutregels na 15 minuten. NAS beschikbaar 10.498→10.696 MiB, vrij 663→359 MiB; test 24,97→234,9 MiB, na browser 357,6 MiB (groei gezien, niet vastgesteld dat die aanhoudt). Productie vooraf 76,71 MiB; nameting niet toegestaan.

**Gezien in de browser op de testserver.** Identiteit vóór login en wijzigingen bevestigd. Vastgepinde Chromium geïsoleerd geïnstalleerd via bestaande Playwright; cookie-inlog volgens voorschrift.

1. Grens via beheer van 8 naar 1, teruggelezen.
2. Twee tabbladen speelden tegelijk: beide videoklokken en frameaantallen gingen vooruit. Twee lokale spelersbeelden (1280×800) gecontroleerd: klok zichtbaar, niet-uniform videobeeld.
3. **Niet bewezen.** Volgende aflevering aangeklikt; controle van voortgaande weergave faalde, geen schermbeeld. Geautomatiseerd gelezen: drie playback-plannen en drie sessiestarts 200, één sessiebeëindiging 204, negen videovragen 206, geen 429. Volgende aflevering: gebruikte sessie en kijkhistorie-start (webcode schrijft die pas op `playing`), eindpositie 0. Server toelating bewezen. Harnasanalyse: stap 3 wacht alleen op doel-URL; de app behoudt bewust de oude video tijdens ophalen van het nieuwe item en remount daarna (web-play-route, item/version-key). Twee afzonderlijke locator-metingen rond 1,8 s bewaken geen elementidentiteit: oude video kan de baseline leveren, nieuwe video terecht bij nul beginnen. Concrete race in de proef, maar de exacte eerste falende subassertie en causaliteit in deze run zijn niet vastgesteld; geen appfout bewezen.
4. Tweede toestel geweigerd: niet kunnen verifiëren, stop bij punt 3.
5. Plaats vrijgegeven en tweede toestel speelt: niet kunnen verifiëren, stop bij punt 3.
6. Grens terug 8 via beheer, onafhankelijk NAS GET bevestigd; bron `env`→`db`. Testsessies ingetrokken; opruimlogin afgemeld, 0 actieve testsessies, streams of omzettingen. Tijdelijke NAS-map, tunnelkopie en tunnel weg; 0 tijdelijke bronmappen. Terugwegreserve bewust bewaard.

**Niet kunnen verifiëren:** terugweg en heruitrol door stop bij punt 3; geen productieback-up/-hersteltest wegens ontbrekend akkoord; geen echte toestelproef, rusttijd 3 minuten, pauze 10 minuten of S7.7-installatie. Test blijft gezond op nieuwe bron, productie op bundel 3. Vervolg: vóór Next de oude videohandle vastleggen; wacht op doelroute én loskoppelen oude node/nieuw element, vervolgens `playing`. Neem twee samples uitsluitend van dezelfde aangesloten nieuwe handle; bewaak andere tab afzonderlijk. Leg benoemde klok-/framedelta’s, zichtbaarheid en melding vast; bij afwijking lokaal spelersbeeld vóór opruimen. Geen herkansing in deze ronde.
