# Pleya Verify: Fly-kiezer op Apple TV

Roadmap A-23d/A-23e. Register FOLLOWUP-1221-FLY-PANEL, samenhang met FOLLOWUP-1220-FLY.

De oorspronkelijke `tvos.player.fly` liep met en zonder #722 vast na Select op de Fly-knop. De diagnoseopname direct na Select toont een provider-assertion: Watch Together werd geselecteerd met de context van het paneel buiten zijn eigen build, in een uitgestelde LayoutBuilder. Die selectie gebeurt nu tijdens de build van het paneel, alleen als Fly open is; de voorwaarden voor Meenemen blijven hetzelfde.

De ongewijzigde `tvos.player.fly` draait **PASS** op een Apple TV 4K-simulator met tvOS 27 en HID: spelerknop, Fly-rij in Video, focus op Opnieuw zoeken en terugspringen met Menu. De drie gerichte widgetsuites leveren 23 geslaagde tests. Geen fysieke slaap-/netwerkproef met iPhone en Apple TV.

| Scherm | Bestand (alle 3840 × 2160) |
| --- | --- |
| Focus op Fly in de speler | `01-player-bar-fly-button.png` |
| Fly-kiezer geopend vanuit de speler | `02-fly-empty-state.png` |
| Focus op Fly in Video | `03-panel-fly-row.png` |
| Fly-kiezer geopend vanuit Video | `04-fly-from-row.png` |

De beelden zijn bekeken. Oorspronkelijke negatieve controle `tvos-player-fly-1797847605861`; diagnose `tvos-player-fly-diagnose-1797848832308`; positieve bundel `.build/pleya-verify/tvos-player-fly-1797848923202/`. De beelden staan in `screenshots/` en de assertions in `report.md` van de lokale bewijsbundel. Geen server- of bronpadwijziging.
