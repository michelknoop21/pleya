package metadata

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"strings"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/nameparse"
)

// episodeStore en episodeProvider zijn optioneel: een store of provider zonder
// afleveringen (de nep-implementaties in oudere tests, een tweede provider)
// laat de serieronde zoals hij was.
type episodeStore interface {
	ShowEpisodes(ctx context.Context, showID id.ID) ([]catalog.ShowEpisode, error)
}

type episodeProvider interface {
	SeasonEpisodes(ctx context.Context, showID, season int) ([]SeasonEpisode, error)
}

// showEpisodes haalt bij een gematchte serie per seizoen de stills, titels, eigen
// providernummers en uitzenddatums van haar afleveringen. Alle provider-I/O gebeurt hier, vóór de publicatie; die
// loopt onder de itemlock en generatieguard van de serie (CommitMetadata).
//
// Een aflevering met een eigen -thumb.jpg of pin krijgt geen providerstill. Een
// seizoen dat niet te lezen was ontbreekt in de uitkomst en blijft dus staan
// zoals het was. retry is het vroegste moment voor een nieuwe poging: snel na
// een fout, na een week als de provider nog geen still of titel heeft.
func (r *Runner) showEpisodes(ctx context.Context, t catalog.MetadataTarget, tmdbID int) ([]catalog.EpisodeMetadata, []preparedArtwork, *time.Time) {
	es, okStore := r.store.(episodeStore)
	ep, okProvider := r.provider.(episodeProvider)
	if !okStore || !okProvider || tmdbID <= 0 {
		return nil, nil, nil
	}
	var retry *time.Time
	later := func(d time.Duration) {
		if n := time.Now().Add(d); retry == nil || n.Before(*retry) {
			retry = &n
		}
	}
	list, err := es.ShowEpisodes(ctx, t.ID)
	if err != nil {
		r.log.Warn("afleveringen lezen mislukt", slog.String("title", t.Title), slog.String("error", err.Error()))
		later(r.retryArtwork)
		return nil, nil, retry
	}

	var out []catalog.EpisodeMetadata
	var prepared []preparedArtwork
	for start := 0; start < len(list); {
		season := list[start].Season
		end := start
		for end < len(list) && list[end].Season == season {
			end++
		}
		eps := list[start:end]
		start = end
		if ctx.Err() != nil {
			break
		}

		got, err := withBackoff(ctx, r, func() ([]SeasonEpisode, error) {
			return ep.SeasonEpisodes(ctx, tmdbID, season)
		})
		if err != nil && !errors.Is(err, catalog.ErrNotFound) {
			r.log.Warn("seizoen ophalen mislukt", slog.String("title", t.Title),
				slog.Int("season", season), slog.String("error", err.Error()))
			later(r.retryArtwork)
			continue
		}
		// Een seizoen dat de provider niet kent, heeft daar ook geen stills.
		byNumber := map[int]SeasonEpisode{}
		known := map[int]int{}
		for _, g := range got {
			byNumber[g.Number] = g
			known[g.Number]++
		}
		local := map[int]int{}
		for _, e := range eps {
			local[e.Number]++
		}
		proven := seasonProven(season, eps, known)
		if !proven && season > 0 {
			later(r.retryUnmatch)
		}
		for _, e := range eps {
			found := byNumber[e.Number]
			u := catalog.EpisodeMetadata{ItemID: e.ID, PreviousTitle: e.Title, Season: season, Number: e.Number, MediaKey: e.MediaKey}
			if proven && known[e.Number] == 1 && local[e.Number] == 1 && pathsProve(e.MediaPaths) {
				u.ProviderID, u.AirDate = found.ID, found.AirDate
			}
			if titleCorrectable(e) && found.Name != "" && !placeholderEpisodeTitle(found.Name, e.Number) {
				u.Title = found.Name
			} else if titleCorrectable(e) && placeholderEpisodeTitle(e.Title, e.Number) {
				later(r.retryUnmatch)
			}
			if !e.LocalPoster {
				u.StillRef = found.StillRef
				if u.StillRef == "" {
					later(r.retryUnmatch)
				}
			}
			if u.StillRef != "" {
				saved, err := r.prepareImageAs(ctx, e.ID, "poster", "still", u.StillRef)
				if err != nil {
					r.log.Warn("still ophalen mislukt", slog.String("title", t.Title),
						slog.String("episode", e.Title), slog.String("error", err.Error()))
					later(r.retryArtwork)
				} else if saved != nil {
					prepared = append(prepared, *saved)
				}
			}
			out = append(out, u)
		}
	}
	return out, prepared, retry
}

// seasonProven zegt of de indeling van een seizoen op schijf die van de provider
// is, voor zover de nummers dat kunnen bewijzen. Het eigen nummer en de
// uitzenddatum van een aflevering komen alleen uit een bewezen seizoen:
//
//   - Seizoen 0 (specials) nooit: de nummering daarvan verschilt per catalogus en
//     per verzamelaar, en een nummer alleen bewijst er niets.
//   - Elke genummerde aflevering op schijf moet bij de provider in dit seizoen
//     bestaan. Eén nummer dat de provider niet kent (doorlopende nummering, een
//     seizoen dat op schijf anders is geknipt) maakt de indeling van het hele
//     seizoen onbewezen, ook voor de nummers die wel bestaan. Dat geldt ook voor
//     een seizoen dat de provider helemaal niet kent.
//
// Een andere volgorde binnen hetzelfde aantal (dvd-volgorde) is aan nummers niet
// te zien en valt buiten wat deze regel bewijst.
func seasonProven(season int, eps []catalog.ShowEpisode, known map[int]int) bool {
	if season <= 0 || len(known) == 0 {
		return false
	}
	for _, e := range eps {
		if known[e.Number] == 0 {
			return false
		}
	}
	return true
}

// pathsProve: elk aanwezig mediabestand van de aflevering noemt seizoen en nummer
// zelf en bevat precies één aflevering. Een dubbele aflevering (S01E01E02) staat
// in de catalogus onder haar eerste nummer; het nummer van de provider voor die
// ene aflevering zou het bestand voor de helft beschrijven.
func pathsProve(paths []string) bool {
	if len(paths) == 0 {
		return false
	}
	for _, p := range paths {
		if proof := nameparse.ProveEpisode(p); !proof.Explicit || proof.Multi {
			return false
		}
	}
	return true
}

// titleCorrectable: een handmatige titel blijft altijd staan (S22.5). Een titel
// die de provider eerder zette, volgt de provider; een titel uit de bestandsnaam
// alleen als het een plaatshouder is.
func titleCorrectable(e catalog.ShowEpisode) bool {
	switch e.TitleSource {
	case catalog.SourceManual:
		return false
	case ProviderTMDB:
		return true
	}
	return placeholderEpisodeTitle(e.Title, e.Number)
}

// placeholderEpisodeTitle herkent een titel die nog niets zegt: "TBA" van Sonarr
// bij een aflevering die nog geen naam heeft, of de terugval "Episode N" van de
// scanner (die TMDB zelf ook geeft zolang er geen naam is).
func placeholderEpisodeTitle(title string, number int) bool {
	t := strings.ToLower(strings.TrimSpace(title))
	switch t {
	case "", "tba", "tbd", "tba.", "to be announced":
		return true
	}
	return t == fmt.Sprintf("episode %d", number) || t == fmt.Sprintf("aflevering %d", number)
}
