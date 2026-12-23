-- 0041 wat de provider over één aflevering bewijst: eigen nummer en uitzenddatum.
--
-- Eigenaar: internal/catalog (publishEpisodes), gevuld door de metadataronde van de
-- gematchte serie (internal/metadata/runner_episodes.go). Een aflevering heeft geen
-- eigen kandidaat in metadata_candidates: wat hier staat hoort bij de match van de
-- serie en bij de plek (seizoen, nummer) waaronder het is opgehaald. Die herkomst
-- staat daarom in dezelfde waarde:
--
--   {"provider":"tmdb","show":"1396","season":1,"number":2,"id":62086,"air_date":"2008-01-27"}
--
-- De leeskant (attachMetadata) toont id en datum alleen zolang show gelijk is aan de
-- toegepaste match van de serie en season/number gelijk zijn aan de huidige nummers
-- van het item. Een gewijzigde of afgewezen match en een hernummerde aflevering
-- maken de waarde dus ongeldig zonder dat elke schrijfweg haar hoeft te wissen.
--
-- Eén jsonb-kolom en geen tabel external_ids: die tabel hoort bij een latere fase
-- (hoofdstuk 17.2), en deze waarde is afgeleid en opnieuw op te halen.
--
-- NULL betekent onbekend, nooit "bestaat niet bij de provider". Geen backfill in
-- SQL: de ronde loopt gematchte series één keer na (pass 5) en vult de kolom.
-- Geen index: de waarde wordt alleen per item gelezen.
-- Terugdraaien: kolom droppen; de velden verdwijnen dan van de lijn (null).

ALTER TABLE media_items ADD COLUMN provider_episode jsonb NULL;

COMMENT ON COLUMN media_items.provider_episode IS
    'Bewezen providergegevens van een aflevering (id, uitzenddatum) met hun herkomst: provider, serienummer, seizoen en nummer. Leeg is onbekend.';
