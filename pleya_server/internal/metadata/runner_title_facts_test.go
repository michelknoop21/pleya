package metadata

// De providergegevens van een film of serie buiten de bewerkbare velden (golf 2
// van het pariteitsplan): publiekscijfer, tagline, studio's, nummers bij andere
// catalogi, titellogo, persoonsnummers en verwante titels. Elke test dekt één
// regel van de ronde, van providerFactsGuardSQL of van de twee leesfilters; de
// provider is een nep-TMDB in het geheugen.

import (
	"context"
	"errors"
	"reflect"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// titleProvider is een nep-TMDB met details per nummer; nooit de echte.
type titleProvider struct {
	details map[int]catalog.MetadataDetails
	fail    map[int]error
	// images telt de opgehaalde afbeeldingen per soort.
	images map[string]int
	calls  int
}

func (p *titleProvider) Search(context.Context, string, string, *int) ([]SearchResult, error) {
	return nil, nil
}
func (p *titleProvider) Details(_ context.Context, _ string, n int) (catalog.MetadataDetails, error) {
	p.calls++
	if err := p.fail[n]; err != nil {
		return catalog.MetadataDetails{}, err
	}
	d, ok := p.details[n]
	if !ok {
		return catalog.MetadataDetails{}, catalog.ErrNotFound
	}
	return d, nil
}
func (p *titleProvider) Image(_ context.Context, kind, ref string) ([]byte, string, error) {
	if p.images == nil {
		p.images = map[string]int{}
	}
	p.images[kind]++
	return []byte("beeld " + ref), ".png", nil
}

type titleFixture struct {
	store *catalog.Store
	pool  *pgxpool.Pool
	ctx   context.Context
	libs  map[string]id.ID
	dir   string
}

func newTitleFixture(t *testing.T) *titleFixture {
	t.Helper()
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatal(err)
	}
	store := catalog.NewStore(pool)
	libs, err := store.SyncLibraries(ctx, []catalog.LibrarySpec{
		{Slug: "films", Title: "Films", Kind: "movies"},
		{Slug: "kinderfilms", Title: "Kinderfilms", Kind: "movies"},
		{Slug: "series", Title: "Series", Kind: "shows"},
	})
	if err != nil {
		t.Fatal(err)
	}
	f := &titleFixture{store: store, pool: pool, ctx: ctx, libs: map[string]id.ID{}, dir: t.TempDir()}
	for _, l := range libs {
		f.libs[l.Slug] = l.ID
	}
	return f
}

func (f *titleFixture) exec(t *testing.T, q string, args ...any) {
	t.Helper()
	if _, err := f.pool.Exec(f.ctx, q, args...); err != nil {
		t.Fatal(err)
	}
}

// title maakt een film of serie en kiest er, als tmdb niet leeg is, een match voor.
func (f *titleFixture) title(t *testing.T, lib, kind, name, tmdb string) id.ID {
	t.Helper()
	itemID, _, err := f.store.ResolveItem(f.ctx, catalog.ItemRef{LibraryID: f.libs[lib], Kind: kind, GroupingKey: name, Title: name})
	if err != nil {
		t.Fatal(err)
	}
	if tmdb != "" {
		f.match(t, itemID, tmdb)
	}
	return itemID
}

func (f *titleFixture) match(t *testing.T, itemID id.ID, tmdb string) {
	t.Helper()
	if err := f.store.SetManualMatch(f.ctx, itemID, ProviderTMDB, tmdb); err != nil {
		t.Fatal(err)
	}
}

func (f *titleFixture) round(t *testing.T, p *titleProvider) RoundStats {
	t.Helper()
	st, _ := testRunner(f.store, p, f.dir).Round(f.ctx)
	return st
}

func (f *titleFixture) item(t *testing.T, itemID id.ID) catalog.Item {
	t.Helper()
	it, err := f.store.Item(f.ctx, itemID)
	if err != nil {
		t.Fatal(err)
	}
	return it
}

// titles geeft de titels van een lijst, op naam.
func (f *titleFixture) titles(t *testing.T, q catalog.Query) []string {
	t.Helper()
	q.Sort = catalog.SortTitle
	page, err := f.store.Items(f.ctx, q)
	if err != nil {
		t.Fatal(err)
	}
	out := []string{}
	for _, it := range page.Items {
		out = append(out, it.Title)
	}
	return out
}

func matrix() catalog.MetadataDetails {
	return catalog.MetadataDetails{
		Summary: "Tekst", LogoRef: "/matrix.png",
		People: []catalog.Person{
			{Name: "Keanu Reeves", Role: "actor", Character: "Neo", TMDBID: 6384, ProfileRef: "/keanu.jpg"},
			{Name: "Joel Silver", Role: "producer", TMDBID: 1091},
		},
		Facts: &catalog.ProviderFacts{Rating: 8.2, Votes: 26100, Tagline: "Welkom", OriginalTitle: "The Matrix",
			Studios: []string{"Warner Bros. Pictures"}, Countries: []string{"US"}, IMDB: "tt0133093", TVDB: 7, Related: []int{604, 605}},
	}
}

// Een toegepaste match levert de gegevens, het logo en de persoonsnummers; de
// nummers bij andere catalogi staan naast het TMDB-nummer.
func TestAppliedMatchCarriesTitleFactsLogoAndPersonNumbers(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}}
	if st := f.round(t, p); st.Matched != 1 {
		t.Fatalf("ronde: %+v", st)
	}
	it := f.item(t, film)
	if it.Facts == nil || !reflect.DeepEqual(*it.Facts, *matrix().Facts) {
		t.Fatalf("facts = %+v", it.Facts)
	}
	if it.LogoID == nil || p.images["logo"] != 1 {
		t.Fatalf("logo %v, %d keer opgehaald", it.LogoID, p.images["logo"])
	}
	for name, ids := range map[string]catalog.ExternalIDs{"external_ids": it.ExternalIDs, "applied_external_ids": it.AppliedExternalIDs} {
		if ids.TMDB == nil || *ids.TMDB != 603 || ids.IMDB == nil || *ids.IMDB != "tt0133093" || ids.TVDB == nil || *ids.TVDB != 7 {
			t.Errorf("%s = %+v", name, ids)
		}
	}
	if len(it.People) != 2 || it.People[0].TMDBID != 6384 || it.People[1].Role != "producer" {
		t.Errorf("people = %+v", it.People)
	}
	// Het logo is geen keuze in het artworkscherm van de beheerder: dat kent
	// alleen poster en achtergrond.
	state, err := f.store.ArtworkState(f.ctx, film)
	if err != nil {
		t.Fatal(err)
	}
	for _, source := range state.Sources {
		if source.Kind == "logo" {
			t.Errorf("het logo staat tussen de artworkkeuzes: %+v", source)
		}
	}
	// Een tweede ronde zonder wijziging haalt niets opnieuw op.
	f.round(t, p)
	if p.calls != 1 || p.images["logo"] != 1 {
		t.Errorf("%d detailaanvragen en %d logo's, verwacht 1 en 1", p.calls, p.images["logo"])
	}
}

// De gegevens horen bij de match waaronder ze zijn opgehaald. Kiest de
// beheerder een andere titel, dan zijn ze meteen weg, en na de ronde staan die
// van de nieuwe titel er; het logo van de oude titel blijft niet hangen.
func TestAnotherMatchWithdrawsTitleFactsAtOnce(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	other := catalog.MetadataDetails{Summary: "Andere film", Facts: &catalog.ProviderFacts{Tagline: "Andere", IMDB: "tt0234215"}}
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix(), 604: other}}
	f.round(t, p)
	oldLogo := f.item(t, film).LogoID
	if oldLogo == nil {
		t.Fatal("geen logo na de eerste ronde")
	}

	f.match(t, film, "604")
	it := f.item(t, film)
	if it.Facts != nil || it.AppliedExternalIDs.IMDB != nil || it.ExternalIDs.IMDB != nil {
		t.Fatalf("na een andere keuze horen de gegevens van 603 weg te zijn: %+v %+v", it.Facts, it.AppliedExternalIDs)
	}
	// Het bewijs van wat gepubliceerd is, blijft: dat was het al vóór deze golf.
	if it.AppliedExternalIDs.TMDB == nil || *it.AppliedExternalIDs.TMDB != 603 {
		t.Fatalf("applied = %+v", it.AppliedExternalIDs)
	}

	f.round(t, p)
	it = f.item(t, film)
	if it.Facts == nil || it.Facts.Tagline != "Andere" || it.Facts.Rating != 0 || len(it.Facts.Related) != 0 {
		t.Fatalf("facts na de nieuwe match = %+v", it.Facts)
	}
	if it.AppliedExternalIDs.IMDB == nil || *it.AppliedExternalIDs.IMDB != "tt0234215" || it.AppliedExternalIDs.TVDB != nil {
		t.Errorf("applied na de nieuwe match = %+v", it.AppliedExternalIDs)
	}
	// 604 heeft geen logo en geen cast: wat van 603 kwam, gaat weg.
	if it.LogoID != nil {
		t.Errorf("het logo van 603 bleef hangen onder match 604")
	}
	if len(it.People) != 0 {
		t.Errorf("de cast van 603 bleef hangen onder match 604: %+v", it.People)
	}
}

// Afwijzen wist alles wat de provider bracht. Een mislukte verversing trekt de
// gegevens in tot de volgende geslaagde ronde: er is dan geen rij meer die zegt
// onder welk nummer ze zijn opgehaald, en zonder dat bewijs blijft het veld leeg.
func TestRejectAndFailureLeaveNoTitleFacts(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}, fail: map[int]error{}}
	f.round(t, p)

	p.fail[603] = errors.New("storing")
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	f.round(t, p)
	it := f.item(t, film)
	if it.Facts != nil || it.AppliedExternalIDs.IMDB != nil {
		t.Fatalf("na een mislukte verversing: %+v %+v", it.Facts, it.AppliedExternalIDs)
	}
	if it.AppliedExternalIDs.TMDB == nil || it.LogoID == nil || len(it.People) != 2 {
		t.Fatalf("een storing hoort het gepubliceerde (match, logo, cast) te laten staan: %+v", it)
	}

	delete(p.fail, 603)
	f.exec(t, `UPDATE metadata_candidates SET next_attempt_at = now() - interval '1 minute' WHERE item_id = $1`, film)
	f.round(t, p)
	if it = f.item(t, film); it.Facts == nil || it.Facts.Rating != 8.2 {
		t.Fatalf("na herstel horen de gegevens terug te zijn: %+v", it.Facts)
	}

	if _, err := f.store.RejectMatch(f.ctx, film, ProviderTMDB); err != nil {
		t.Fatal(err)
	}
	it = f.item(t, film)
	if it.Facts != nil || it.LogoID != nil || len(it.People) != 0 || !it.AppliedExternalIDs.IsZero() {
		t.Fatalf("na afwijzen: %+v", it)
	}
}

// Wat in de rij staat is alleen bewijs zolang de rij een gepubliceerde match
// beschrijft, en alleen in de vorm van het contract.
func TestStoredTitleFactsAreNoProofOutsideTheAppliedMatch(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	f.round(t, &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix()}})
	if f.item(t, film).Facts == nil {
		t.Fatal("geen gegevens na de ronde")
	}
	restore := `UPDATE metadata_candidates SET state = 'matched', provider = 'tmdb', external_id = '603',
		applied_provider = 'tmdb', applied_external_id = '603', application_state = 'applied', application_error_code = NULL WHERE item_id = $1`
	for name, q := range map[string]string{
		"de rij noemt een ander nummer dan het gepubliceerde": `UPDATE metadata_candidates SET external_id = '999' WHERE item_id = $1`,
		"het gepubliceerde nummer is een ander":               `UPDATE metadata_candidates SET applied_external_id = '999' WHERE item_id = $1`,
		"de publicatie is niet bevestigd":                     `UPDATE metadata_candidates SET application_state = 'pending' WHERE item_id = $1`,
		"de rij is geen geslaagde match":                      `UPDATE metadata_candidates SET state = 'unmatched' WHERE item_id = $1`,
		"een andere provider":                                 `UPDATE metadata_candidates SET provider = 'anders', applied_provider = 'anders' WHERE item_id = $1`,
	} {
		f.exec(t, q, film)
		if it := f.item(t, film); it.Facts != nil || it.AppliedExternalIDs.IMDB != nil || it.ExternalIDs.IMDB != nil {
			t.Errorf("%s: de gegevens gingen toch de lijn op: %+v", name, it.Facts)
		}
		f.exec(t, restore, film)
		if f.item(t, film).Facts == nil {
			t.Fatalf("%s: herstel mislukt", name)
		}
	}

	// Een beschadigde waarde is onbekend, geen leesfout en geen half cijfer.
	f.exec(t, `UPDATE metadata_candidates SET details = jsonb_set(details, '{facts}',
		'{"rating":55,"votes":3,"imdb":"x","tvdb":-2,"countries":["Nederland","NL"],"tagline":"blijft"}') WHERE item_id = $1`, film)
	it := f.item(t, film)
	want := catalog.ProviderFacts{Tagline: "blijft", Countries: []string{"NL"}}
	if it.Facts == nil || !reflect.DeepEqual(*it.Facts, want) || it.AppliedExternalIDs.IMDB != nil || it.AppliedExternalIDs.TVDB != nil {
		t.Errorf("beschadigde waarde: %+v %+v", it.Facts, it.AppliedExternalIDs)
	}
	f.exec(t, `UPDATE metadata_candidates SET details = jsonb_set(details, '{facts}', '"kapot"') WHERE item_id = $1`, film)
	if it := f.item(t, film); it.Facts != nil {
		t.Errorf("onleesbare waarde: %+v", it.Facts)
	}
}

// Bestaande bibliotheken: ronde 6 loopt gematchte films en series één keer na.
func TestPassSixRevisitsMoviesAndShowsOnce(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "")
	serie := f.title(t, "series", "show", "Moon News", "")
	// De stand van een bibliotheek op de vorige versie: gematcht en toegepast op
	// ronde 5, geen herhaling gepland, en nog geen van de nieuwe gegevens.
	for item, ext := range map[id.ID]string{film: "603", serie: "10"} {
		f.exec(t, `INSERT INTO metadata_candidates (item_id, provider, state, external_id, manual, attempts, pass,
			applied_provider, applied_external_id, application_state, last_attempt_at, details)
			VALUES ($1, 'tmdb', 'matched', $2, false, 1, 5, 'tmdb', $2, 'applied', now(), '{"summary":"oud"}')`, item, ext)
	}
	due := func() int {
		t.Helper()
		list, err := f.store.MetadataDue(f.ctx, ProviderTMDB, currentPass, nil, 50)
		if err != nil {
			t.Fatal(err)
		}
		return len(list)
	}
	if n := due(); n != 2 {
		t.Fatalf("%d titels aan de beurt, verwacht de film en de serie", n)
	}
	if it := f.item(t, film); it.Facts != nil {
		t.Fatalf("vóór de naloopronde horen er geen gegevens te zijn: %+v", it.Facts)
	}
	show := matrix()
	show.LogoRef, show.People = "", nil
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix(), 10: show}}
	f.round(t, p)
	if it := f.item(t, film); it.Facts == nil || it.LogoID == nil {
		t.Errorf("de film kreeg de gegevens niet: %+v", it)
	}
	if it := f.item(t, serie); it.Facts == nil || it.Facts.Rating != 8.2 {
		t.Errorf("de serie kreeg de gegevens niet: %+v", it.Facts)
	}
	if n := due(); n != 0 {
		t.Fatalf("na één naloop horen beide met rust gelaten te worden, %d aan de beurt", n)
	}
	f.round(t, p)
	if p.calls != 2 {
		t.Errorf("%d detailaanvragen, verwacht één per titel", p.calls)
	}
}

// Verwante titels zijn titels uit de eigen catalogus waarvan het toegepaste
// TMDB-nummer op de lijst van TMDB staat: zelfde soort, binnen de opgegeven
// bibliotheken, en nooit op titel.
func TestRelatedTitlesAreOnlyAppliedMatchesOnTheProvidersList(t *testing.T) {
	f := newTitleFixture(t)
	film := f.title(t, "films", "movie", "The Matrix", "603")
	f.title(t, "films", "movie", "Reloaded", "604")
	f.title(t, "kinderfilms", "movie", "Revolutions", "605")
	f.title(t, "films", "movie", "Niet op de lijst", "700")
	afgewezen := f.title(t, "films", "movie", "Afgewezen", "604")
	f.title(t, "films", "movie", "The Matrix Reloaded zonder match", "")
	// Een serie met hetzelfde nummer is een andere titel: het nummer is per soort.
	f.title(t, "series", "show", "Serie 604", "604")
	plain := catalog.MetadataDetails{Summary: "x"}
	p := &titleProvider{details: map[int]catalog.MetadataDetails{603: matrix(), 604: plain, 605: plain, 700: plain}}
	f.round(t, p)
	// Een rij die de titel zelf noemt (de client van de provider laat dat nooit
	// door, een beschadigde rij wel): de titel is niet verwant aan zichzelf.
	f.exec(t, `UPDATE metadata_candidates SET details = jsonb_set(details, '{facts,related}', '[603, 604, 605]') WHERE item_id = $1`, film)
	if _, err := f.store.RejectMatch(f.ctx, afgewezen, ProviderTMDB); err != nil {
		t.Fatal(err)
	}

	related, err := f.store.RelatedTo(f.ctx, film)
	if err != nil {
		t.Fatal(err)
	}
	q := catalog.Query{Kinds: []string{"movie"}, Filters: catalog.Filters{Related: &related}}
	if got := f.titles(t, q); !reflect.DeepEqual(got, []string{"Reloaded", "Revolutions"}) {
		t.Errorf("verwant voor wie alles ziet: %v", got)
	}
	// Een profiel dat alleen "films" mag zien, krijgt de titel uit "kinderfilms" niet.
	q.LibraryIDs = []id.ID{f.libs["films"]}
	if got := f.titles(t, q); !reflect.DeepEqual(got, []string{"Reloaded"}) {
		t.Errorf("verwant voor wie alleen films ziet: %v", got)
	}
	q.LibraryIDs = []id.ID{}
	if got := f.titles(t, q); len(got) != 0 {
		t.Errorf("verwant zonder zichtbare bibliotheek: %v", got)
	}

	// De lijst hoort bij de toegepaste match van de brontitel: staat de rij er
	// nog maar is de publicatie niet bevestigd, dan is er geen lijst.
	f.exec(t, `UPDATE metadata_candidates SET application_state = 'pending' WHERE item_id = $1`, film)
	if related, err = f.store.RelatedTo(f.ctx, film); err != nil || len(related.Numbers) != 0 {
		t.Errorf("zonder bevestigde publicatie hoort de lijst leeg te zijn: %+v %v", related, err)
	}
	f.exec(t, `UPDATE metadata_candidates SET application_state = 'applied' WHERE item_id = $1`, film)
	f.match(t, film, "700")
	if related, err = f.store.RelatedTo(f.ctx, film); err != nil || len(related.Numbers) != 0 {
		t.Errorf("na een andere keuze hoort de lijst leeg te zijn: %+v %v", related, err)
	}
	if _, err := f.store.RelatedTo(f.ctx, id.New()); !errors.Is(err, catalog.ErrNotFound) {
		t.Errorf("onbekend item: %v", err)
	}
}

// De titels van één persoon: op het persoonsnummer dat de providerronde zette,
// nooit op naam, en binnen de opgegeven bibliotheken.
func TestPersonTitlesGoByTheProvidersPersonNumber(t *testing.T) {
	f := newTitleFixture(t)
	f.title(t, "films", "movie", "The Matrix", "603")
	f.title(t, "kinderfilms", "movie", "Toy Story 4", "301528")
	f.title(t, "series", "show", "Serie met Keanu", "10")
	naam := f.title(t, "films", "movie", "Zelfde naam uit een nfo", "")
	keanu := catalog.Person{Name: "Keanu Reeves", Role: "actor", TMDBID: 6384}
	p := &titleProvider{details: map[int]catalog.MetadataDetails{
		603:    matrix(),
		301528: {Summary: "x", People: []catalog.Person{keanu}},
		10:     {Summary: "x", People: []catalog.Person{keanu, {Name: "Iemand", Role: "actor", TMDBID: 63840}}},
	}}
	f.round(t, p)
	// Dezelfde naam zonder nummer, zoals een .nfo hem geeft.
	if err := f.store.ApplyMetadata(f.ctx, naam, catalog.SourceNFO, catalog.MetadataDetails{People: []catalog.Person{{Name: "Keanu Reeves", Role: "actor"}}}); err != nil {
		t.Fatal(err)
	}

	number := 6384
	q := catalog.Query{Kinds: []string{"movie", "show"}, Filters: catalog.Filters{PersonTMDB: &number}}
	if got := f.titles(t, q); !reflect.DeepEqual(got, []string{"Serie met Keanu", "The Matrix", "Toy Story 4"}) {
		t.Errorf("titels van 6384 voor wie alles ziet: %v", got)
	}
	q.LibraryIDs = []id.ID{f.libs["films"], f.libs["series"]}
	if got := f.titles(t, q); !reflect.DeepEqual(got, []string{"Serie met Keanu", "The Matrix"}) {
		t.Errorf("titels van 6384 zonder kinderfilms: %v", got)
	}
	// 638 en 63840 zijn andere mensen.
	other := 638
	q = catalog.Query{Kinds: []string{"movie", "show"}, Filters: catalog.Filters{PersonTMDB: &other}}
	if got := f.titles(t, q); len(got) != 0 {
		t.Errorf("titels van 638: %v", got)
	}
}
