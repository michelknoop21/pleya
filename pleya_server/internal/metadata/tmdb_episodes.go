package metadata

import (
	"context"
	"errors"
	"fmt"
	"net/url"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

// stillSize is de maat voor een afleveringsstill. TMDB kent voor stills alleen
// w92, w185, w300 en original; w300 is te klein voor een kaart op een tv, en de
// artworkladder verkleint zelf.
// https://developer.themoviedb.org/reference/configuration-details
const stillSize = "original"

// SeasonEpisode is één aflevering uit de seizoensroute van de provider.
type SeasonEpisode struct {
	Number   int
	Name     string
	StillRef string
	// ID is het eigen nummer van de aflevering bij de provider, 0 als die er geen gaf.
	ID int
	// AirDate is de uitzenddatum als 2006-01-02, leeg als de provider er geen
	// geldige gaf.
	AirDate string
}

// SeasonEpisodes leest naam, still, eigen nummer en uitzenddatum van alle
// afleveringen van één seizoen in één aanvraag, in plaats van één per aflevering.
// De externe nummers van een aflevering (tvdb, imdb) vragen bij TMDB één aanvraag
// per aflevering en worden daarom niet opgehaald. Een antwoord dat over een ander
// seizoen gaat dan gevraagd, is een fout en geen lijst. Dezelfde hosts, sleutel,
// groottegrens en redirectweigering als Details.
// https://developer.themoviedb.org/reference/tv-season-details
func (c *TMDB) SeasonEpisodes(ctx context.Context, showID, season int) ([]SeasonEpisode, error) {
	if showID <= 0 || season < 0 {
		return nil, errors.New("ongeldige seizoensidentiteit")
	}
	var raw struct {
		Season   *int `json:"season_number"`
		Episodes []struct {
			ID      int    `json:"id"`
			Number  int    `json:"episode_number"`
			Season  *int   `json:"season_number"`
			Name    string `json:"name"`
			Still   string `json:"still_path"`
			AirDate string `json:"air_date"`
		} `json:"episodes"`
	}
	path := fmt.Sprintf("/tv/%d/season/%d", showID, season)
	if err := c.getJSON(ctx, path, url.Values{"language": {c.language}}, &raw); err != nil {
		return nil, err
	}
	if raw.Season != nil && *raw.Season != season {
		return nil, fmt.Errorf("provider antwoordde met seizoen %d op de vraag naar seizoen %d", *raw.Season, season)
	}
	out := make([]SeasonEpisode, 0, len(raw.Episodes))
	for _, e := range raw.Episodes {
		if e.Number <= 0 {
			continue
		}
		// Een aflevering die zichzelf in een ander seizoen plaatst, hoort niet in
		// deze lijst en mag een nummer hier niet bezetten.
		if e.Season != nil && *e.Season != season {
			continue
		}
		if e.ID < 0 {
			e.ID = 0
		}
		if !catalog.ValidAirDate(e.AirDate) {
			e.AirDate = ""
		}
		ref := e.Still
		// Een verwijzing die geen eenvoudig pad is, wordt niet opgehaald.
		if !ValidImageRef(ref) {
			ref = ""
		}
		out = append(out, SeasonEpisode{Number: e.Number, Name: strings.TrimSpace(e.Name), StillRef: ref, ID: e.ID, AirDate: e.AirDate})
	}
	return out, nil
}
