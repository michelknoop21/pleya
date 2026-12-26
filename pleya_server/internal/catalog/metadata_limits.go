package catalog

import (
	"strings"
	"unicode"
	"unicode/utf8"
)

// Grenzen voor beschrijvende tekst, in tekens. Een beheerder die er overheen
// gaat krijgt een fout (ValidateMetadataOverrides); tekst van een provider of
// uit een .nfo wordt ingekort, want daar is niemand om iets aan te vragen.
const (
	maxTitleRunes         = 500
	maxSummaryRunes       = 20000
	maxContentRatingRunes = 100
	maxGenres             = 50
	maxGenreRunes         = 100
	maxPeople             = 100
	maxPersonRunes        = 200
	maxAlternatives       = 50
	maxReferenceRunes     = 500
	maxTaglineRunes       = 500
	maxStudios            = 50
	maxStudioRunes        = 200
	maxCountries          = 50
	maxRelatedNumbers     = 50
)

// clip maakt vreemde tekst opslaanbaar: geldige UTF-8 zonder NUL (dat weigert
// Postgres, en dan mislukt de hele publicatie) van hooguit max tekens. De snede
// valt nooit in een teken, ook niet tussen een letter en zijn accent of midden
// in een samengestelde emoji.
func clip(text string, max int) string {
	text = strings.TrimSpace(strings.ReplaceAll(strings.ToValidUTF8(text, ""), "\x00", ""))
	if len(text) <= max || utf8.RuneCountInString(text) <= max {
		return text
	}
	const joiner = '\u200d'
	runes := []rune(text)
	cut := max
	for cut > 0 && (unicode.Is(unicode.M, runes[cut]) || runes[cut] == joiner || runes[cut-1] == joiner ||
		unicode.Is(unicode.Sk, runes[cut]) && runes[cut] > unicode.MaxLatin1) {
		cut--
	}
	if cut == 0 {
		cut = max // alleen losse accenten: dan maar op een codepunt
	}
	return strings.TrimSpace(string(runes[:cut]))
}

// limited geeft een kopie met alle tekst binnen de grenzen. Elke weg waarlangs
// details de database in gaan loopt hierdoor.
func (d MetadataDetails) limited() MetadataDetails {
	d.Summary = clip(d.Summary, maxSummaryRunes)
	d.ContentRating = clip(d.ContentRating, maxContentRatingRunes)
	d.PosterRef, d.BackdropRef, d.LogoRef = reference(d.PosterRef), reference(d.BackdropRef), reference(d.LogoRef)
	d.Facts = d.Facts.limited()

	var genres []string
	seen := map[string]bool{}
	for _, g := range d.Genres {
		if g = clip(g, maxGenreRunes); g != "" && !seen[g] && len(genres) < maxGenres {
			seen[g] = true
			genres = append(genres, g)
		}
	}
	d.Genres = genres

	var people []Person
	for _, p := range d.People {
		p.Name, p.Role, p.Character = clip(p.Name, maxPersonRunes), clip(p.Role, maxPersonRunes), clip(p.Character, maxPersonRunes)
		p.ProfileRef, p.TMDBID = reference(p.ProfileRef), max(p.TMDBID, 0)
		if p.Name != "" && len(people) < maxPeople {
			people = append(people, p)
		}
	}
	d.People = people

	var alternatives []Alternative
	for _, a := range d.Alternatives {
		a.Title = clip(a.Title, maxTitleRunes)
		if a.ExternalID = reference(a.ExternalID); a.ExternalID != "" && len(alternatives) < maxAlternatives {
			alternatives = append(alternatives, a)
		}
	}
	d.Alternatives = alternatives

	var episodes []EpisodeMetadata
	for _, e := range d.Episodes {
		e.Title, e.StillRef = clip(e.Title, maxTitleRunes), reference(e.StillRef)
		// Wat de provider over de aflevering bewees: een datum en een nummer die
		// de vorm niet hebben, zijn niet bewezen.
		if e.ProviderID = max(e.ProviderID, 0); !ValidAirDate(e.AirDate) {
			e.AirDate = ""
		}
		episodes = append(episodes, e)
	}
	d.Episodes = episodes
	return d
}

// limited geeft een kopie van de providergegevens binnen de grenzen, of nil als
// er dan niets overblijft. Tekst wordt ingekort; een cijfer, nummer of code die
// de vorm niet heeft valt weg, want een halve is een andere. De vormen zijn
// dezelfde als waarop de leeskant toetst (providerFactsWire).
func (f *ProviderFacts) limited() *ProviderFacts {
	if f == nil {
		return nil
	}
	out := *f
	// De vergelijking is zo geschreven dat ook NaN afvalt: die is niet op te slaan.
	if !(out.Votes >= 1 && out.Rating > 0 && out.Rating <= 10) {
		out.Rating, out.Votes = 0, 0
	}
	out.Tagline = clip(out.Tagline, maxTaglineRunes)
	out.OriginalTitle = clip(out.OriginalTitle, maxTitleRunes)
	out.Studios = nil
	seenStudio := map[string]bool{}
	for _, s := range f.Studios {
		if s = clip(s, maxStudioRunes); s != "" && !seenStudio[s] && len(out.Studios) < maxStudios {
			seenStudio[s] = true
			out.Studios = append(out.Studios, s)
		}
	}
	out.Countries = nil
	seenCountry := map[string]bool{}
	for _, c := range f.Countries {
		if countryPattern.MatchString(c) && !seenCountry[c] && len(out.Countries) < maxCountries {
			seenCountry[c] = true
			out.Countries = append(out.Countries, c)
		}
	}
	if !imdbIDPattern.MatchString(out.IMDB) {
		out.IMDB = ""
	}
	out.TVDB = max(out.TVDB, 0)
	out.Related = nil
	seenRelated := map[int]bool{}
	for _, n := range f.Related {
		if n > 0 && !seenRelated[n] && len(out.Related) < maxRelatedNumbers {
			seenRelated[n] = true
			out.Related = append(out.Related, n)
		}
	}
	if out.IsZero() {
		return nil
	}
	return &out
}

// limitedDetails is limited voor een optionele waarde.
func limitedDetails(d *MetadataDetails) *MetadataDetails {
	if d == nil {
		return nil
	}
	out := d.limited()
	return &out
}

// reference laat een verwijzing heel of helemaal weg: een halve is een andere.
func reference(ref string) string {
	if clip(ref, maxReferenceRunes) != ref {
		return ""
	}
	return ref
}
