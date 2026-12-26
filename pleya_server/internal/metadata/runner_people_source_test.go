package metadata

// Cast en makers komen uit de .nfo waar een .nfo ze levert (DEC-153 punt 3);
// de provider vult people alleen aan waar geen .nfo dat doet.

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"reflect"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/nfo"
)

func nfoCast(n int) ([]nfo.Person, []catalog.Person) {
	var side []nfo.Person
	var want []catalog.Person
	for i := 0; i < n; i++ {
		name := fmt.Sprintf("NFO Acteur %d", i)
		side = append(side, nfo.Person{Name: name, Role: "actor", Character: "Rol"})
		want = append(want, catalog.Person{Name: name, Role: "actor", Character: "Rol"})
	}
	return side, want
}

func peopleSource(t *testing.T, f *titleFixture, item id.ID) string {
	t.Helper()
	fields, err := f.store.MetadataFields(f.ctx, item)
	if err != nil {
		t.Fatal(err)
	}
	return fields.Fields["people"].Source
}

// Een titel met dertig acteurs uit de .nfo houdt die dertig door de
// providerronde heen, na een afgewezen match en na de ronde daarna. De andere
// gegevens van de provider komen wel.
func TestNFOCastSurvivesTheProviderRoundAndARejectedMatch(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "")
	zonder := f.title(t, "films", "movie", "Zonder cast in de nfo", "")
	sidePeople, want := nfoCast(30)
	side := fakeSidecar{film: {Summary: "nfo tekst", People: sidePeople}, zonder: {Summary: "nfo tekst"}}
	check := func(when string) {
		t.Helper()
		if got := f.item(t, film).People; !reflect.DeepEqual(got, want) {
			t.Fatalf("%s: %d personen, verwacht de dertig uit de .nfo: %+v", when, len(got), got)
		}
		if src := peopleSource(t, f, film); src != catalog.SourceNFO {
			t.Fatalf("%s: bron van people is %q", when, src)
		}
	}
	// De stand van vóór de update: alleen de sidecarronde.
	if _, err := testRunner(f.store, nil, f.dir).WithSidecar(side).Round(f.ctx); err != nil {
		t.Fatal(err)
	}
	check("na de sidecarronde")

	f.match(t, film, "603")
	f.match(t, zonder, "604")
	other := matrix()
	other.LogoRef = ""
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix(), 604: other}}
	if st, err := testRunner(f.store, p, f.dir).WithSidecar(side).Round(f.ctx); err != nil || st.Matched != 2 {
		t.Fatalf("providerronde: %+v %v", st, err)
	}
	check("na de providerronde")
	if it := f.item(t, film); it.Facts == nil || it.Facts.Rating != 8.2 || it.LogoID == nil {
		t.Fatalf("de andere providergegevens horen wel te komen: %+v", it)
	}
	// Een .nfo zonder cast en makers: daar vult de provider aan.
	if it := f.item(t, zonder); len(it.People) != 2 || it.People[0].TMDBID != 6384 || peopleSource(t, f, zonder) != ProviderTMDB {
		t.Fatalf("zonder cast in de .nfo hoort de provider aan te vullen: %+v", it.People)
	}

	if _, err := f.store.RejectMatch(f.ctx, film, ProviderTMDB); err != nil {
		t.Fatal(err)
	}
	check("na het afwijzen")
	if _, err := f.store.RejectMatch(f.ctx, zonder, ProviderTMDB); err != nil {
		t.Fatal(err)
	}
	if it := f.item(t, zonder); len(it.People) != 0 {
		t.Fatalf("de cast van de afgewezen match hoort weg te zijn: %+v", it.People)
	}
	if _, err := testRunner(f.store, p, f.dir).WithSidecar(side).Round(f.ctx); err != nil {
		t.Fatal(err)
	}
	check("na de ronde daarna")
}

// Krijgt een titel later een .nfo met cast, dan vervangt die de lijst van de
// provider; en ontgrendelt de beheerder zijn eigen lijst, dan komt de .nfo terug
// en niet de provider.
func TestNFOCastReplacesProviderCastAndIsTheFallbackOfAManualList(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}}
	f.round(t, p)
	if peopleSource(t, f, film) != ProviderTMDB {
		t.Fatal("zonder .nfo hoort de provider de cast te leveren")
	}
	sidePeople, want := nfoCast(3)
	side := fakeSidecar{film: {Summary: "nfo tekst", People: sidePeople}}
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	if _, err := testRunner(f.store, p, f.dir).WithSidecar(side).Round(f.ctx); err != nil {
		t.Fatal(err)
	}
	if got := f.item(t, film).People; !reflect.DeepEqual(got, want) || peopleSource(t, f, film) != catalog.SourceNFO {
		t.Fatalf("de .nfo hoort de lijst van de provider te vervangen: %+v", got)
	}

	if err := f.store.SetMetadataOverrides(f.ctx, film, map[string]json.RawMessage{"people": json.RawMessage(`[{"name":"Eigen Naam","role":"producer"}]`)}); err != nil {
		t.Fatal(err)
	}
	if err := f.store.DeleteMetadataOverride(f.ctx, film, "people"); err != nil {
		t.Fatal(err)
	}
	if got := f.item(t, film).People; !reflect.DeepEqual(got, want) || peopleSource(t, f, film) != catalog.SourceNFO {
		t.Fatalf("na ontgrendelen hoort de .nfo terug te komen: %+v", got)
	}
}

type logoFails struct{ *titleProvider }

func (p logoFails) Image(ctx context.Context, kind, ref string) ([]byte, string, error) {
	if kind == "logo" {
		return nil, "", errors.New("logo stuk")
	}
	return p.titleProvider.Image(ctx, kind, ref)
}

// Een logo dat niet op te halen is, zet de titel niet opnieuw in de rij: de
// match en de gegevens staan er, alleen het logo ontbreekt.
func TestAFailingLogoDoesNotRequeueTheTitle(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}}
	if st, err := testRunner(f.store, logoFails{p}, f.dir).Round(f.ctx); err != nil || st.Matched != 1 {
		t.Fatalf("ronde: %+v %v", st, err)
	}
	var planned bool
	if err := f.pool.QueryRow(f.ctx, `SELECT next_attempt_at IS NOT NULL FROM metadata_candidates WHERE item_id = $1`, film).Scan(&planned); err != nil {
		t.Fatal(err)
	}
	it := f.item(t, film)
	if planned || it.Facts == nil || it.LogoID != nil {
		t.Fatalf("herhaling gepland: %v, facts %v, logo %v", planned, it.Facts != nil, it.LogoID)
	}
}

// Kon de provider de nieuwe velden van een antwoord niet lezen (een afwijkend
// type), dan is dat geen bewijs dat de titel geen cast of logo meer heeft: wat
// een eerdere ronde plaatste blijft staan tot een ronde die ze wel kon lezen.
func TestUnreadableNewFieldsKeepThePublishedCastAndLogo(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}}
	f.round(t, p)
	before := f.item(t, film)
	if len(before.People) != 2 || before.LogoID == nil {
		t.Fatalf("uitgangspunt: %+v", before)
	}

	// Hetzelfde antwoord, maar de nieuwe velden waren onleesbaar.
	p.details[603] = catalog.MetadataDetails{Summary: "Nieuwe tekst", FactsUnread: true}
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	if st := f.round(t, p); st.Matched != 1 {
		t.Fatalf("ronde: %+v", st)
	}
	after := f.item(t, film)
	if after.Summary == nil || *after.Summary != "Nieuwe tekst" {
		t.Fatalf("de leesbare velden horen wel ververst te zijn: %v", after.Summary)
	}
	if !reflect.DeepEqual(after.People, before.People) || after.LogoID == nil || *after.LogoID != *before.LogoID {
		t.Fatalf("cast of logo is opgeruimd op een onleesbaar antwoord: %+v logo %v", after.People, after.LogoID)
	}

	// Een leesbaar antwoord zonder cast en logo ruimt ze wel op.
	p.details[603] = catalog.MetadataDetails{Summary: "Nieuwe tekst"}
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	f.round(t, p)
	if it := f.item(t, film); len(it.People) != 0 || it.LogoID != nil {
		t.Fatalf("een leesbaar antwoord zonder cast en logo hoort ze weg te halen: %+v logo %v", it.People, it.LogoID)
	}
}

// Een andere keuze met een onleesbaar antwoord laat niets van de vorige titel
// staan: cast, persoonsnummers en logo horen bij de toegepaste match.
func TestUnreadableNewFieldsDoNotKeepThePreviousMatch(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{
		603: matrix(), 604: {Summary: "Andere film", FactsUnread: true},
	}}
	f.round(t, p)
	if before := f.item(t, film); len(before.People) != 2 || before.LogoID == nil {
		t.Fatalf("uitgangspunt: %+v", before)
	}
	person := 6384
	byPerson := catalog.Query{Kinds: []string{"movie"}, Filters: catalog.Filters{PersonTMDB: &person}}
	if got := f.titles(t, byPerson); len(got) != 1 {
		t.Fatalf("uitgangspunt persoonsroute: %v", got)
	}

	f.match(t, film, "604")
	f.round(t, p)
	it := f.item(t, film)
	if it.AppliedExternalIDs.TMDB == nil || *it.AppliedExternalIDs.TMDB != 604 {
		t.Fatalf("de nieuwe match hoort toegepast te zijn: %+v", it.AppliedExternalIDs)
	}
	if len(it.People) != 0 || it.LogoID != nil {
		t.Fatalf("cast of logo van de vorige match staat onder de nieuwe: %+v logo %v", it.People, it.LogoID)
	}
	if got := f.titles(t, byPerson); len(got) != 0 {
		t.Fatalf("de persoonsroute geeft de titel nog op de vorige match: %v", got)
	}
}

// Afwijzen ruimt ook op wat een onleesbaar antwoord liet staan.
func TestRejectingClearsWhatAnUnreadableAnswerKept(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}}
	f.round(t, p)
	p.details[603] = catalog.MetadataDetails{Summary: "Nieuwe tekst", FactsUnread: true}
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	f.round(t, p)
	if it := f.item(t, film); len(it.People) != 2 || it.LogoID == nil {
		t.Fatalf("uitgangspunt: %+v logo %v", it.People, it.LogoID)
	}
	if _, err := f.store.RejectMatch(f.ctx, film, ProviderTMDB); err != nil {
		t.Fatal(err)
	}
	if it := f.item(t, film); len(it.People) != 0 || it.LogoID != nil {
		t.Fatalf("na afwijzen staat er nog cast of logo: %+v logo %v", it.People, it.LogoID)
	}
}
