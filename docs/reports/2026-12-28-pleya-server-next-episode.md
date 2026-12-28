# Volgende aflevering op Pleya Server

Roadmap: A-11 / A-12. Fix: `632fc70f3`.

- Melding op fysieke Apple TV, build 474: de volgende aflevering ontbreekt bij rechtstreeks afspelen. Alleen-lezen vastgesteld: zeven afleveringen aanwezig, alle zeven hebben een mediaversie.
- Oorzaak: `fetchClientSideEpisodeQueue` antwoordde null terwijl Pleya Server geen serverwachtrij heeft. De gedeelde navigatie behandelde dit als geen lokale wachtrij. De bestaande gepagineerde descendants en gedeelde kijkvolgorde vullen deze nu. Een expliciete shuffle wordt behouden en het huidige item uitgelijnd.
- Negatieve controles met fictieve server: vorige aflevering null vóór fix; shuffle wordt false zonder guard; Specials staan verkeerd zonder sortering. Alle drie aantoonbaar rood.
- 79 gerichte tests groen (browse, episode navigation, sequential launcher, Unified adjacency). Volledige `scripts/ci_checks.sh --with-unused` groen. Onafhankelijke review vond shuffle-risico; na correctie herreview akkoord en tests groen.
- Unified impact: geen wijziging aan serverprotocol, geen cross-source-hop toegevoegd. De gedeelde guard behoudt de gekozen expliciete shuffle; dezelfde speler en knoppen blijven. Bij ontbrekende uitzenddata bepaalt de gedeelde comparator de volgorde.
- Niet bewezen: fysieke spelerbediening en overgang naar een volgende aflevering op Apple TV; geen echte accounts gebruikt in geautomatiseerde tests. Geen nieuwe UI-layout. Geen serverwijziging.
