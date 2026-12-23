-- 0042 het titellogo als derde soort providerafbeelding (golf 2 van het
-- pariteitsplan, S28.4).
--
-- Eigenaar: internal/catalog (upsertProviderArtwork, reconcileProviderArtwork),
-- gevuld door de metadataronde naast poster en backdrop. Een logo volgt dezelfde
-- levensloop als de providerposter: het hoort bij de match waaronder het is
-- opgehaald, een andere match vervangt of verwijdert het en een afwijzing wist het.
--
-- Alleen de CHECK wordt verruimd; bestaande rijen blijven geldig en er is geen
-- backfill. De overige gegevens van golf 2 (publiekscijfer, tagline, studio's,
-- nummers bij andere catalogi, aanbevolen titels) staan in het bestaande
-- metadata_candidates.details en vragen geen kolom.
-- Terugdraaien: de logorijen verwijderen en de oude CHECK terugzetten; het veld
-- artwork.logo_id is dan null.

ALTER TABLE provider_artwork DROP CONSTRAINT provider_artwork_kind_check;
ALTER TABLE provider_artwork ADD CONSTRAINT provider_artwork_kind_check
    CHECK (kind IN ('poster', 'backdrop', 'logo'));
