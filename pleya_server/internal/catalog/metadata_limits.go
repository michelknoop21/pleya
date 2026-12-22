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
	d.PosterRef, d.BackdropRef = reference(d.PosterRef), reference(d.BackdropRef)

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
		episodes = append(episodes, e)
	}
	d.Episodes = episodes
	return d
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
