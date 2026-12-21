-- 0038 het pogingskenmerk van een rotatie, op het token dat ervoor week.
--
-- Eigenaar: internal/auth. Een toestel ververst, de server roteert, en het antwoord
-- komt nooit aan: de Apple TV viel in slaap of de tunnel viel weg. Uren later biedt
-- het toestel hetzelfde oude token opnieuw aan. Buiten het respijt van twee minuten
-- (DEC-117) was dat hergebruik en ging de hele sessie eruit, terwijl niemand anders
-- dan de eigenaar iets had aangeboden.
--
-- Een langer respijt helpt een dief evenveel als de eigenaar. Een bewijs niet: de
-- client stuurt bij de rotatie een eigen willekeurig kenmerk mee (attempt_id), en
-- deze kolom bewaart de hash ervan op het token dat ROTEERDE, dus op de oude rij.
-- Komt dat token terug met hetzelfde kenmerk en is de opvolger nooit aangeboden, dan
-- is het dezelfde poging en krijgt de aanvrager een verse rotatie. Zonder kenmerk of
-- met een ander kenmerk verandert er niets.
--
-- Alleen de hash staat hier, nooit het kenmerk: een databasedump levert geen bewijs
-- op. NULL bij een rotatie zonder kenmerk, bij elke rij van vóór deze migratie en
-- bij een token dat door een herhaling week.
--
-- Geen backfill en geen index: de rij wordt altijd op token_hash gevonden.
-- Terugdraaien: kolom droppen, het gedrag van vóór deze migratie komt terug.

ALTER TABLE auth_refresh_tokens ADD COLUMN rotation_attempt_hash bytea NULL;

COMMENT ON COLUMN auth_refresh_tokens.rotation_attempt_hash IS
    'Hash van het pogingskenmerk (attempt_id) van de rotatie die dit token verving. Leeg zonder kenmerk.';
