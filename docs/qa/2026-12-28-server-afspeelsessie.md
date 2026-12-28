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

## Herhaling 28 december 2026

**Open, wacht op Michel:** testserverproef en terugweg geslaagd; productie niet gewijzigd. Na `EINDE VAN DE PROMPT` geen losse akkoordregel: **nee**, vóór de ronde vastgelegd. Voor productie nog verse nachtback-up (schema 42, ≤24 uur), hersteltest 42→42 en expliciet akkoord. Geen toestelproef, pauze 10 minuten of rusttijd 3 minuten.

**Geautomatiseerd getest.** Vaste SHA `35acd2596888422388f2a94527440b601974eed3`; verplichte pushchecks groen: Sanity 52299971434, Server/Web 52299971481, Verify 52299971364. #841/#878/#889/#897 aanwezig; #893 alleen test, #892 alleen README; migratie 0042. Test in bestaande private opstelling; twee alleen-lezen lokale mediakoppelingen, 785 mappen, 0 leesfouten, conservatief 1.570/8.192 bewakingen (19,2%). B3-reserve van vorige ronde behouden: image-ID `9776e51ad57864afbc6debc13658b08da55aa7df36156230e4d6cf2a02668f68`, gemaakt 26 december 13:50:35 CET, anders dan draaiende image; drie composekopieën intact. Testuitrol 15:37:05 en heruitrol 15:56:24 CET: beide readyz 200, healthy/unless-stopped/0 herstarts, capability waar, manifest en service worker beide HTTP 200; elk keten 24/24. Geen nieuwe upgrade-back-up. Test scaninterval 0 zonder overrides, geen nieuwe terugvalwaarschuwing of bewakingsregel. Na 15 minuten eerste uitrol 0 foutregels; één HTTP context-canceled fout bij sluiten browser, geen serverstoring bewezen. Na heruitrol na 15 minuten opnieuw readyz/manifest/worker 200, healthy/unless-stopped/0 herstarts, capability waar, 0 foutregels en 0 terugvalwaarschuwingen.

| Meting | Schema / gebruikers / bibliotheken / items / kijkstatussen / hoofdtitels | Grens |
| --- | --- | --- |
| Test voor, direct na en 15 min na eerste uitrol | 42 / 1 / 3 / 6.911 / 4 / 319 | 8 |
| Test na browser, terugweg en direct na heruitrol | 42 / 1 / 3 / 6.911 / 5 / 319 | 8 |
| Test na 15 minuten heruitrol | 42 / 1 / 3 / 6.911 / 5 / 319 | 8 |
| Productie voor en na, alleen gelezen | 42 / 2 / 2 / 6.904 / 41 / 313 | 8 |

Geheugen NAS beschikbaar/vrij eerste 10.327/706→10.351/267 MiB, test 27,5→220,7 MiB; heruitrol 10.362/190→10.358/253 MiB, test 94,73→1.024 MiB. Bij heruitrol groeide het testgeheugen met 929 MiB; NAS beschikbaar bleef vrijwel gelijk (-4 MiB). Verdere groei niet gemeten, aandachtspunt. Productie alleen vooraf gemeten 27,6 en 25,18 MiB.

**Gezien in de browser op de testserver (één poging, alle punten geslaagd).** Test-ID vóór login en wijzigingen bevestigd; gepinde Chromium in twee onafhankelijke browsercontexten, cookie-inlog volgens voorschrift. Geen titels/schermbeelden gedeeld; zes lokale beelden gecontroleerd.

1. Grens via beheer van 8 naar 1.
2. Twee tabs spelen tegelijk. Voorgrond A +2,401 s/60 frames, B +2,404 s/60; andere klok +2,397/+2,404 s.
3. Vaste oude handle vóór Next; doelroute, oud losgekoppeld, nieuw verbonden en onderscheiden, `playing` met readyState 4. Op vaste nieuwe handle A +2,356 s/60 frames, B +2,404 s/60; andere klok +2,405/+2,404 s. Beide samples verbonden, videobeeld zichtbaar, geen melding; bij elke voorgrondmeting document visible. Andere tab-klok vooruit, ook daar document visible in deze Chromium-proef. Vorige race niet meer mogelijk; oorzaak eerder falen niet met zekerheid bewezen.
4. Tweede browser krijgt grensmelding, video gepauzeerd en klok <0,3 s; eerste tabs +2,405/+2,404 s en elk 60 frames. Lokaal beeld toont grensmelding en retry.
5. Beide eerste spelers gesloten, nodes los en 2× sessie-eind HTTP 204. Tweede browser probeert opnieuw en speelt +2,402 s/61 frames op dezelfde handle, zichtbaar zonder melding.
6. Grens via beheer terug 8, onafhankelijk GET bevestigd, bron db→db; 0 actieve testsessies/streams/omzettingen, opruimlogin afgemeld, tunnel en tijdelijke NAS-map weg. Terugwegreserve bewust bewaard.

**Geautomatiseerd getest, terugweg.** Exact B3-image boven vermeld gestart op bestaande database, readyz 200, healthy/unless-stopped/0 herstarts, capability `stream_session_end` niet waar; schema/aantallen/grens onveranderd. Daarna heruitrol vaste bron, capability weer waar en bovenstaande ketenproef/15-minutenmeting. S7.7 alleen serverbestanden getest; echte installatie/offline open. Geen productieback-up/-hersteltest noch productie-uitrol.
