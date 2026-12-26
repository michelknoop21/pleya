package catalog

import (
	"encoding/json"
	"math"
	"reflect"
	"strings"
	"testing"
	"unicode/utf8"
)

func TestClipCutsOnACharacterBoundary(t *testing.T) {
	for _, tc := range []struct{ name, in, want string }{
		{"kort", " Pilot ", "Pilot"},
		{"precies", "abcde", "abcde"},
		{"meerbyte blijft heel", "ééééééé", "ééééé"},
		{"accent niet los", "abcde\u0301fg", "abcd"},
		{"huidskleur niet los", "abcd👍\U0001F3FDxyz", "abcd"},
		{"samengestelde emoji niet los", "abc👩\u200d🚀xyz", "abc"},
		{"spatie op de snede", "abcd efg", "abcd"},
		{"nul en kapotte bytes", "a\x00b\xffc", "abc"},
	} {
		if got := clip(tc.in, 5); got != tc.want {
			t.Errorf("%s: %q, verwacht %q", tc.name, got, tc.want)
		}
	}
	if got := clip(strings.Repeat("\u0301", 9), 5); len([]rune(got)) != 5 {
		t.Errorf("losse accenten: %q", got)
	}
}

// hostile is tekst zoals een provider hem niet hoort te sturen: een NUL, kapotte
// bytes en veel te lang.
var hostile = "a\x00b\xff" + strings.Repeat("é", 3*maxSummaryRunes)

// fillHostile zet elk veld onder v op een waarde die de grenzen overschrijdt:
// elke tekst op hostile, elk getal negatief, elke lijst op 150 elementen.
func fillHostile(v reflect.Value) {
	switch v.Kind() {
	case reflect.String:
		v.SetString(hostile)
	case reflect.Int, reflect.Int64:
		v.SetInt(-7)
	case reflect.Float64:
		v.SetFloat(math.NaN())
	case reflect.Bool:
		v.SetBool(true)
	case reflect.Pointer:
		v.Set(reflect.New(v.Type().Elem()))
		fillHostile(v.Elem())
	case reflect.Slice:
		v.Set(reflect.MakeSlice(v.Type(), 150, 150))
		for i := range v.Len() {
			fillHostile(v.Index(i))
		}
	case reflect.Array: // id.ID
	case reflect.Struct:
		for i := range v.NumField() {
			fillHostile(v.Field(i))
		}
	default:
		panic("fillHostile kent " + v.Kind().String() + " niet; breid de test uit")
	}
}

// notProviderText zijn de velden die niet van buiten komen: de ronde leest ze
// uit de eigen catalogus en de publicatie vergelijkt er letterlijk mee, dus
// inkorten zou de vergelijking breken. Elk ander tekstveld moet begrensd zijn.
var notProviderText = map[string]string{
	"Episodes[].PreviousTitle": "de titel die nu in de catalogus staat",
	"Episodes[].MediaKey":      "afdruk van de eigen bestandsrijen",
	"Episodes[].ItemID":        "eigen id",
	"Episodes[].Season":        "het seizoensnummer uit de eigen catalogus",
	"Episodes[].Number":        "het afleveringsnummer uit de eigen catalogus",
}

// notCounted zijn lijsten zonder eigen maximum: er is één element per
// aflevering in de eigen catalogus.
var notCounted = map[string]bool{"Episodes": true}

// checkLimited loopt elk veld van een begrensde waarde af.
func checkLimited(t *testing.T, path string, v reflect.Value) {
	t.Helper()
	if _, skip := notProviderText[path]; skip {
		return
	}
	switch v.Kind() {
	case reflect.String:
		s := v.String()
		if strings.ContainsRune(s, 0) || !utf8.ValidString(s) || utf8.RuneCountInString(s) > maxSummaryRunes {
			t.Errorf("%s is niet begrensd: %d tekens, NUL %v, geldige UTF-8 %v",
				path, utf8.RuneCountInString(s), strings.ContainsRune(s, 0), utf8.ValidString(s))
		}
	case reflect.Int, reflect.Int64:
		if v.Int() < 0 {
			t.Errorf("%s is negatief gebleven: %d", path, v.Int())
		}
	case reflect.Float64:
		if f := v.Float(); math.IsNaN(f) || math.IsInf(f, 0) || f < 0 {
			t.Errorf("%s is geen bruikbaar getal: %v", path, f)
		}
	case reflect.Pointer:
		if !v.IsNil() {
			checkLimited(t, path, v.Elem())
		}
	case reflect.Slice:
		if v.Len() > maxPeople && !notCounted[path] {
			t.Errorf("%s heeft %d elementen en dus geen maximum", path, v.Len())
		}
		for i := range v.Len() {
			checkLimited(t, path+"[]", v.Index(i))
		}
	case reflect.Struct:
		for i := range v.NumField() {
			checkLimited(t, strings.TrimPrefix(path+"."+v.Type().Field(i).Name, "."), v.Field(i))
		}
	}
}

// K rij 27: elke tekst, elk getal en elke lijst die als details de database in
// gaat is begrensd. De test loopt de velden van MetadataDetails zelf af: een
// veld dat er later bij komt en niet door limited loopt, maakt hem rood.
func TestEveryFieldOfMetadataDetailsIsLimited(t *testing.T) {
	var d MetadataDetails
	fillHostile(reflect.ValueOf(&d).Elem())
	out := d.limited()
	checkLimited(t, "", reflect.ValueOf(out))
	// Het resultaat moet op te slaan zijn: jsonb weigert NaN en \u0000.
	raw, err := json.Marshal(out)
	if err != nil || strings.Contains(string(raw), `\u0000`) {
		t.Fatalf("de begrensde waarde is niet op te slaan: %v", err)
	}
	// limited werkt op een kopie: de aanroeper houdt wat hij had.
	if d.Facts.Tagline != hostile || d.People[0].ProfileRef != hostile {
		t.Error("limited heeft de waarde van de aanroeper gewijzigd")
	}
}

func TestProviderFactsKeepWhatIsValidAndDropTheRest(t *testing.T) {
	in := &ProviderFacts{Rating: 7.4, Votes: 120, Tagline: " In space\x00 no one ", OriginalTitle: "Alien",
		Studios: []string{"Brandywine", "Brandywine", "", strings.Repeat("s", 900)}, Countries: []string{"US", "us", "GBR", "US", "GB"},
		IMDB: "tt0078748", TVDB: 12, Related: []int{5, -1, 5, 0, 9}}
	got := in.limited()
	if got.Rating != 7.4 || got.Votes != 120 || got.Tagline != "In space no one" || got.OriginalTitle != "Alien" ||
		got.IMDB != "tt0078748" || got.TVDB != 12 {
		t.Errorf("geldige waarden zijn gewijzigd: %+v", got)
	}
	if len(got.Studios) != 2 || got.Studios[0] != "Brandywine" || len(got.Studios[1]) != maxStudioRunes {
		t.Errorf("studio's: %d", len(got.Studios))
	}
	if strings.Join(got.Countries, ",") != "US,GB" || len(got.Related) != 2 || got.Related[0] != 5 || got.Related[1] != 9 {
		t.Errorf("landen %v, verwant %v", got.Countries, got.Related)
	}
	for name, bad := range map[string]*ProviderFacts{
		"cijfer zonder stemmen": {Rating: 8},
		"cijfer boven tien":     {Rating: 11, Votes: 3},
		"NaN":                   {Rating: math.NaN(), Votes: 3},
		"vreemd nummer":         {IMDB: "tt12", TVDB: -4},
		"alleen witruimte":      {Tagline: " \x00 "},
	} {
		if got := bad.limited(); got != nil {
			t.Errorf("%s: %+v hoort niets op te leveren", name, got)
		}
	}
	if (*ProviderFacts)(nil).limited() != nil {
		t.Error("niets hoort niets te blijven")
	}
}
