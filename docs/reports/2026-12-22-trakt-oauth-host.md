# Trakt: OAuth-host wijzigen

Roadmap: BP-07. Unified impact: geen wijziging in cataloguskoppeling of kijkstatus.

Trakt gaat vanaf 1 februari 2027 de OAuth-host afdwingen ([aankondiging](https://github.com/trakt/trakt-api/discussions/1031), [hostverdeling](https://developer.trakt.tv/docs/api-url)). Device-code, pollen, token vernieuwen en intrekken gaan naar `auth.trakt.tv`. De openbare en ingelogde data-API blijft op `api.trakt.tv`. De bestaande response-URL voor activering blijft leidend. Geen wijziging in sessieopslag, releasegates of secrets.

Bewijs: gerichte negatieve controle faalt vóór de wijziging op de oude OAuth-host. Daarna 37 gerichte tests groen met een nagebootste Trakt-client, plus de lokale `scripts/ci_checks.sh` groen. Geen live sign-in, toestelproef, review of release bewezen. Voor release: apparaatlogin met werkelijk geretourneerde URL, tokenvernieuwing en sessiebehoud plus intrekken testen met een testaccount op de te leveren build. Houd rekening met review- en uitroltijd vóór 1 februari.
