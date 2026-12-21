# Pleya Verify: opnieuw aanmelden op Apple TV

Roadmap: C-05. Register: FOLLOWUP-1220-PLEYAAUTH. Scenario: `tvos.server.reauth` **PASS** op 21 december 2026, Apple TV 4K-simulator met tvOS 27.0 en idb-HID. Alleen de lokale Pleya Verify-fixture; geen NAS, productieaccount of fysiek toestel.

Fixture: een opgeslagen verbinding krijgt bij de volgende cold start een geweigerde verversing. Het openbare info-antwoord blijft beschikbaar. De test verifieert de aanvankelijke focus op Opnieuw aanmelden, Menu sluit de dialoog en zet focus op dezelfde serverrij, en Select opent het formulier met server en account vooringevuld. Het scenario verstuurt het wachtwoord niet. Bij Menu wordt na de herstelde focus ook het einde van de sluitanimatie afgewacht, voordat het ontbreken van de dialoog wordt getoetst.

## Schermmanifest

Bewijsbundel: `.build/pleya-verify/tvos-server-reauth-1797847525097/`. Originele PNG's (3840 × 2160) en UI-bomen zitten in de lokale, gegenereerde bewijsbundel, niet in de broncode. De drie beelden zijn bekeken.

| Scherm | Bestand in `screenshots/` | SHA-256 |
| --- | --- | --- |
| Geweigerde server, focus op Opnieuw aanmelden | `01-status-sign-in-again-focused.png` | `1f68c2d255081da52f200b9c64096a5bcfcf3c961b9f3bca58fd27df1752aedb` |
| Na Menu: dialoog dicht, focus terug op serverrij | `02-menu-returns-to-server.png` | `e95fa404cf5f21b34808f73b1297a052ca14b29007bcdcb13b15fd04ae9bdfd7` |
| Na Select: serveradres en fixture-account ingevuld | `03-sign-in-prefilled.png` | `afcd94cbca453ff6f27082cca83b89980c90d9b05b3f9a8980fb883026871788` |

De laatste opname toont focus op Server wijzigen; deze proef claimt geen autofocus op Wachtwoord. Opnieuw aanmelden en een nacht slaap op de echte Apple TV blijven aparte toestelacceptatie.
