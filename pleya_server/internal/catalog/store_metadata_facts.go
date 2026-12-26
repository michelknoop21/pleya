package catalog

// Providergegevens van een film of serie buiten de bewerkbare velden (golf 2
// van het pariteitsplan, S28.3 tot S28.9): lezen, en de twee leesvragen die erop
// leunen (verwante titels, titels van één persoon).
//
// Er is geen eigen kolom. De gegevens staan in metadata_candidates.details, die
// saveCandidate in dezelfde rij en dezelfde transactie schrijft als external_id.
// Een andere keuze van de beheerder (SetManualMatch), een afwijzing
// (RejectMatch) en een mislukte poging zetten details op NULL. Daardoor hoeft
// geen schrijfweg de gegevens apart in te trekken, en raakt de publicatie van
// een film geen kolom die op een ouder schema ontbreekt (de back-uprepetities
// publiceren en verwerpen een film op schema 32).

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"strconv"

	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// MaxRelated is de bovengrens op het aantal aanbevolen providernummers dat de
// leeskant van één titel gebruikt, wat er ook in de rij staat.
const MaxRelated = 20

// providerFactsGuardSQL is de voorwaarde waaronder details->'facts' van
// kandidaat c op de lijn mag: de rij beschrijft een geslaagde match, en precies
// die match is ook gepubliceerd. Tussen een nieuwe keuze en haar publicatie, na
// een mislukte poging en na een afwijzing is de voorwaarde onwaar.
func providerFactsGuardSQL(c string) string {
	return fmt.Sprintf(`%[1]s.state = 'matched' AND %[1]s.application_state = 'applied'
		AND %[1]s.provider = 'tmdb' AND %[1]s.applied_provider = %[1]s.provider
		AND %[1]s.applied_external_id = %[1]s.external_id`, c)
}

var (
	imdbIDPattern  = regexp.MustCompile(`^tt[0-9]{5,10}$`)
	countryPattern = regexp.MustCompile(`^[A-Z]{2}$`)
)

// providerFactsWire leest een waarde die de leesquery al tegen de toegepaste
// match heeft gehouden, en laat alles weg wat de vorm van het contract niet
// heeft: de rij is door een eerdere versie of met de hand te beschadigen, en een
// ongeldig cijfer of nummer is geen bewijs.
func providerFactsWire(raw []byte) *ProviderFacts {
	if len(raw) == 0 {
		return nil
	}
	var f ProviderFacts
	if err := json.Unmarshal(raw, &f); err != nil {
		return nil
	}
	if f.Votes < 1 || f.Rating <= 0 || f.Rating > 10 {
		f.Rating, f.Votes = 0, 0
	}
	if !imdbIDPattern.MatchString(f.IMDB) {
		f.IMDB = ""
	}
	if f.TVDB < 0 {
		f.TVDB = 0
	}
	countries := f.Countries[:0]
	for _, c := range f.Countries {
		if countryPattern.MatchString(c) {
			countries = append(countries, c)
		}
	}
	f.Countries = countries
	if f.IsZero() {
		return nil
	}
	return &f
}

func (f *ProviderFacts) externalIDs() (*string, *int) {
	var imdb *string
	var tvdb *int
	if f.IMDB != "" {
		v := f.IMDB
		imdb = &v
	}
	if f.TVDB > 0 {
		v := f.TVDB
		tvdb = &v
	}
	return imdb, tvdb
}

// relatedNumbers geeft de aanbevolen providernummers als tekst, zoals
// applied_external_id ze bewaart.
func (f *ProviderFacts) relatedNumbers() []string {
	out := []string{}
	if f == nil {
		return out
	}
	for _, n := range f.Related {
		if n > 0 && len(out) < MaxRelated {
			out = append(out, strconv.Itoa(n))
		}
	}
	return out
}

// RelatedFilter beperkt een lijst tot de titels die bij één titel horen
// (GET /items/{item_id}/related). Numbers zijn de providernummers die TMDB bij
// die titel aanbeveelt; een titel telt alleen mee als haar eigen toegepaste
// match een van die nummers is. De aanroeper zet Query.Kinds op de soort van de
// brontitel, want een TMDB-nummer is per soort.
type RelatedFilter struct {
	ItemID  id.ID
	Numbers []string
}

// RelatedTo geeft het filter voor de verwante titels van itemID, of ErrNotFound
// als het item niet bestaat. Een titel zonder toegepaste match of zonder
// aanbevelingen geeft een filter dat niets vindt: dat is een lege lijst en geen
// fout.
func (s *Store) RelatedTo(ctx context.Context, itemID id.ID) (RelatedFilter, error) {
	var raw []byte
	err := s.pool.QueryRow(ctx, `
		SELECT CASE WHEN `+providerFactsGuardSQL("c")+` THEN c.details->'facts' END
		FROM media_items i LEFT JOIN metadata_candidates c ON c.item_id = i.id AND i.kind IN ('movie', 'show')
		WHERE i.id = $1`, itemID).Scan(&raw)
	if errors.Is(err, pgx.ErrNoRows) {
		return RelatedFilter{}, ErrNotFound
	}
	if err != nil {
		return RelatedFilter{}, fmt.Errorf("verwante titels lezen: %w", err)
	}
	return RelatedFilter{ItemID: itemID, Numbers: providerFactsWire(raw).relatedNumbers()}, nil
}
