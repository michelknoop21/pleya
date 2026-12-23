package metadata

import (
	"math"
	"regexp"
	"strings"
	"unicode/utf8"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

// factsAppend zijn de onderdelen die Details in dezelfde aanvraag meevraagt.
// https://developer.themoviedb.org/docs/append-to-response
const factsAppend = ",credits,images,external_ids,recommendations"

// Grenzen op wat één titel bewaart en verstuurt.
const (
	maxCast        = 20
	maxCrewPerRole = 5
	maxStudios     = 10
	maxCountries   = 10
	maxRelated     = 20
	maxFactText    = 500
)

// tmdbFacts is het deel van het detailantwoord dat de gegevens van golf 2
// draagt (S28.3 tot S28.9). Films en series delen de vorm op de titel na.
type tmdbFacts struct {
	VoteAverage         float64 `json:"vote_average"`
	VoteCount           int     `json:"vote_count"`
	Tagline             string  `json:"tagline"`
	OriginalTitle       string  `json:"original_title"`
	OriginalName        string  `json:"original_name"`
	IMDBID              string  `json:"imdb_id"`
	ProductionCompanies []struct {
		Name string `json:"name"`
	} `json:"production_companies"`
	ProductionCountries []struct {
		Code string `json:"iso_3166_1"`
	} `json:"production_countries"`
	OriginCountry []string `json:"origin_country"`
	ExternalIDs   struct {
		IMDB string `json:"imdb_id"`
		TVDB int    `json:"tvdb_id"`
	} `json:"external_ids"`
	Credits struct {
		Cast []struct {
			ID        int    `json:"id"`
			Name      string `json:"name"`
			Character string `json:"character"`
			Profile   string `json:"profile_path"`
		} `json:"cast"`
		Crew []struct {
			ID      int    `json:"id"`
			Name    string `json:"name"`
			Job     string `json:"job"`
			Profile string `json:"profile_path"`
		} `json:"crew"`
	} `json:"credits"`
	Images struct {
		Logos []struct {
			Ref      string  `json:"file_path"`
			Language *string `json:"iso_639_1"`
		} `json:"logos"`
	} `json:"images"`
	Recommendations struct {
		Results []struct {
			ID int `json:"id"`
		} `json:"results"`
	} `json:"recommendations"`
}

var (
	imdbPattern    = regexp.MustCompile(`^tt[0-9]{5,10}$`)
	countryPattern = regexp.MustCompile(`^[A-Z]{2}$`)
)

// crewRoles zegt welke functie bij de provider welke rol op de lijn is. Alleen
// deze functies: een uitvoerend producent of een scenarist van één aflevering
// is niet wat een detailscherm onder "producent" of "schrijver" verwacht.
var crewRoles = map[string]string{
	"Director":   "director",
	"Screenplay": "writer",
	"Writer":     "writer",
	"Story":      "writer",
	"Producer":   "producer",
}

// logoLanguages is de taalvoorkeur voor het titellogo: de taal van de server,
// dan Engels, dan een logo zonder taal. De provider levert alleen die drie.
func (c *TMDB) logoLanguages() string {
	lang := strings.ToLower(c.language)
	if i := strings.Index(lang, "-"); i > 0 {
		lang = lang[:i]
	}
	if lang == "" || lang == "en" {
		return "en,null"
	}
	return lang + ",en,null"
}

func factText(s string) string {
	s = strings.TrimSpace(s)
	if utf8.RuneCountInString(s) > maxFactText {
		return ""
	}
	return s
}

// facts vult out met wat het detailantwoord over de gevraagde titel zegt. De
// aanroeper heeft al vastgesteld dat het antwoord over die titel gaat. Wat de
// provider niet of ongeldig geeft blijft leeg: leeg is onbekend.
func (c *TMDB) facts(kind string, d *tmdbDetails, out *catalog.MetadataDetails) {
	f := catalog.ProviderFacts{Tagline: factText(d.Tagline)}
	// Een cijfer zonder stemmen is geen cijfer: de provider geeft dan 0.
	if d.VoteCount > 0 && d.VoteAverage > 0 && d.VoteAverage <= 10 {
		f.Rating = math.Round(d.VoteAverage*10) / 10
		f.Votes = d.VoteCount
	}
	f.OriginalTitle = factText(d.OriginalTitle)
	if kind == "show" {
		f.OriginalTitle = factText(d.OriginalName)
	}
	for _, company := range d.ProductionCompanies {
		if name := factText(company.Name); name != "" && len(f.Studios) < maxStudios {
			f.Studios = append(f.Studios, name)
		}
	}
	countries := d.OriginCountry
	if len(d.ProductionCountries) > 0 {
		countries = nil
		for _, country := range d.ProductionCountries {
			countries = append(countries, country.Code)
		}
	}
	for _, code := range countries {
		if countryPattern.MatchString(code) && len(f.Countries) < maxCountries {
			f.Countries = append(f.Countries, code)
		}
	}
	for _, imdb := range []string{d.ExternalIDs.IMDB, d.IMDBID} {
		if imdbPattern.MatchString(imdb) {
			f.IMDB = imdb
			break
		}
	}
	if d.ExternalIDs.TVDB > 0 {
		f.TVDB = d.ExternalIDs.TVDB
	}
	seen := map[int]bool{}
	for _, r := range d.Recommendations.Results {
		if r.ID > 0 && r.ID != d.ID && !seen[r.ID] && len(f.Related) < maxRelated {
			seen[r.ID] = true
			f.Related = append(f.Related, r.ID)
		}
	}
	if !f.IsZero() {
		out.Facts = &f
	}

	// De provider sorteert logo's zelf op waardering; binnen die volgorde wint
	// de taal van de server, dan Engels, dan een logo zonder taal. Een SVG valt
	// af op ValidImageRef: de artworkroute levert alleen rasterbeelden.
	best := 3
	want := strings.Split(c.logoLanguages(), ",")
	for _, logo := range d.Images.Logos {
		if !ValidImageRef(logo.Ref) {
			continue
		}
		lang := "null"
		if logo.Language != nil && *logo.Language != "" {
			lang = *logo.Language
		}
		for rank, w := range want {
			if w == lang && rank < best {
				best, out.LogoRef = rank, logo.Ref
			}
		}
	}

	out.People = append(out.People, c.people(d)...)
}

// people zet cast en crew om. Een persoon draagt het nummer van de provider
// alleen als dat positief is; de portretverwijzing wordt bewaard en nog niet
// opgehaald (dat zou één afbeeldingsaanvraag per persoon zijn).
func (c *TMDB) people(d *tmdbDetails) []catalog.Person {
	var out []catalog.Person
	type key struct {
		id   int
		name string
		role string
	}
	seen := map[key]bool{}
	add := func(id int, name, role, character, profile string) bool {
		name = strings.TrimSpace(name)
		if name == "" || utf8.RuneCountInString(name) > 200 {
			return false
		}
		if id < 0 {
			id = 0
		}
		k := key{id, name, role}
		if seen[k] {
			return false
		}
		seen[k] = true
		character = strings.TrimSpace(character)
		if utf8.RuneCountInString(character) > 200 {
			character = ""
		}
		if id == 0 || !ValidImageRef(profile) {
			profile = ""
		}
		out = append(out, catalog.Person{Name: name, Role: role, Character: character, TMDBID: id, ProfileRef: profile})
		return true
	}
	cast := 0
	for _, p := range d.Credits.Cast {
		if cast >= maxCast {
			break
		}
		if add(p.ID, p.Name, "actor", p.Character, p.Profile) {
			cast++
		}
	}
	perRole := map[string]int{}
	for _, p := range d.Credits.Crew {
		role, ok := crewRoles[p.Job]
		if !ok || perRole[role] >= maxCrewPerRole {
			continue
		}
		if add(p.ID, p.Name, role, "", p.Profile) {
			perRole[role]++
		}
	}
	return out
}
