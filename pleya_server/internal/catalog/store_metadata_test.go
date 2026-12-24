package catalog_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// metadataFixture legt één bibliotheek met twee films en een aflevering aan.
func metadataFixture(t *testing.T) (*catalog.Store, context.Context, map[string]id.ID, *pgxpool.Pool) {
	t.Helper()
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}
	store := catalog.NewStore(pool)
	libs, err := store.SyncLibraries(ctx, []catalog.LibrarySpec{{Slug: "films", Title: "Films", Kind: "movies"}})
	if err != nil {
		t.Fatal(err)
	}
	ids := map[string]id.ID{}
	for _, row := range []struct{ key, kind, title, parent string }{
		{"alien", "movie", "Alien", ""}, {"heat", "movie", "Heat", ""},
		{"show", "show", "Dark", ""}, {"season", "season", "Seizoen 1", "show"},
	} {
		itemID := id.New()
		ids[row.key] = itemID
		var parent any
		if row.parent != "" {
			parent = ids[row.parent]
		}
		if _, err := pool.Exec(ctx, `
			INSERT INTO media_items (id, library_id, parent_id, kind, grouping_key, title, year)
			VALUES ($1, $2, $3, $4, $5, $6, 1979)`, itemID, libs[0].ID, parent, row.kind, row.key, row.title); err != nil {
			t.Fatal(err)
		}
	}
	return store, ctx, ids, pool
}

// openGenreGate geeft elke film en serie genres zodat de dekkingspoort (B2)
// openstaat; de tests die genres lezen gaan over iets anders dan de poort.
func openGenreGate(t *testing.T, ctx context.Context, pool *pgxpool.Pool) {
	t.Helper()
	if _, err := pool.Exec(ctx, `UPDATE media_items SET genres = ARRAY['x'] WHERE kind IN ('movie', 'show') AND genres IS NULL`); err != nil {
		t.Fatal(err)
	}
}

func TestMetadataDueSkipsDoneAmbiguousAndSeasons(t *testing.T) {
	store, ctx, ids, _ := metadataFixture(t)

	due, err := store.MetadataDue(ctx, "tmdb", 1, nil, 10)
	if err != nil || len(due) != 3 {
		t.Fatalf("MetadataDue = %d items, %v; verwacht twee films en een serie, geen seizoen", len(due), err)
	}
	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["show"], Provider: "tmdb", State: catalog.CandidateAmbiguous})

	if err := store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["alien"], Provider: "tmdb", State: catalog.CandidateAmbiguous}); err != nil {
		t.Fatal(err)
	}
	past := time.Now().Add(-time.Hour)
	if err := store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["heat"], Provider: "tmdb", State: catalog.CandidateUnmatched, NextAttempt: &past}); err != nil {
		t.Fatal(err)
	}
	due, _ = store.MetadataDue(ctx, "tmdb", 1, nil, 10)
	if len(due) != 1 || due[0].ID != ids["heat"] {
		t.Fatalf("na ambigu en een verlopen unmatched hoort alleen Heat terug te komen, kreeg %+v", due)
	}

	future := time.Now().Add(time.Hour)
	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["heat"], Provider: "tmdb", State: catalog.CandidateUnmatched, NextAttempt: &future})
	if due, _ = store.MetadataDue(ctx, "tmdb", 1, nil, 10); len(due) != 0 {
		t.Fatalf("een unmatched met een toekomstige poging kwam al terug: %+v", due)
	}

	// exclude houdt een item dat deze ronde al is geprobeerd buiten beeld.
	if _, err := store.MetadataDue(ctx, "tmdb", 1, []id.ID{ids["alien"]}, 10); err != nil {
		t.Fatal(err)
	}
}

// Zonder sleutel draait de ronde op naam 'nfo': een nagelopen item komt niet meer
// terug, en dat zegt niets over wat een provider er later van vindt.
func TestSidecarRoundRemembersWhatItChecked(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)
	due := func(provider string) map[id.ID]bool {
		t.Helper()
		targets, err := store.MetadataDue(ctx, provider, 3, nil, 10)
		if err != nil {
			t.Fatal(err)
		}
		out := map[id.ID]bool{}
		for _, target := range targets {
			out[target.ID] = true
		}
		return out
	}
	if !due(catalog.SourceNFO)[ids["alien"]] {
		t.Fatal("een nieuw item hoort aan de beurt te zijn")
	}
	if err := store.MarkSidecarChecked(ctx, ids["alien"]); err != nil {
		t.Fatal(err)
	}
	if due(catalog.SourceNFO)[ids["alien"]] {
		t.Fatal("een nagelopen item kwam terug")
	}
	if !due(catalog.SourceNFO)[ids["heat"]] {
		t.Fatal("een ander item viel weg")
	}
	if !due("tmdb")[ids["alien"]] {
		t.Fatal("een provider hoort het item nog te zien")
	}
	if _, err := pool.Exec(ctx, `UPDATE media_items SET sidecar_checked_at = now() - interval '8 days' WHERE id = $1`, ids["alien"]); err != nil {
		t.Fatal(err)
	}
	if !due(catalog.SourceNFO)[ids["alien"]] {
		t.Fatal("een bijgewerkte .nfo komt zo nooit meer door")
	}
}

// updated_at is wat clients op verversen zetten, dus dezelfde waarden opnieuw
// schrijven raakt de rij niet.
func TestApplyMetadataLeavesTheItemAloneWithoutChanges(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)
	details := catalog.MetadataDetails{Summary: "Plot", Genres: []string{"Horror"}, ContentRating: "16",
		People: []catalog.Person{{Name: "Ridley Scott", Role: "director"}}}
	if err := store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, details); err != nil {
		t.Fatal(err)
	}
	stamp := time.Date(2020, 1, 2, 3, 4, 5, 0, time.UTC)
	if _, err := pool.Exec(ctx, `UPDATE media_items SET updated_at = $2 WHERE id = $1`, ids["alien"], stamp); err != nil {
		t.Fatal(err)
	}
	if err := store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, details); err != nil {
		t.Fatal(err)
	}
	var got time.Time
	if err := pool.QueryRow(ctx, `SELECT updated_at FROM media_items WHERE id = $1`, ids["alien"]).Scan(&got); err != nil {
		t.Fatal(err)
	}
	if !got.Equal(stamp) {
		t.Fatalf("ongewijzigde gegevens raakten de rij: %v", got)
	}
	details.Summary = "Nieuwe plot"
	if err := store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, details); err != nil {
		t.Fatal(err)
	}
	if err := pool.QueryRow(ctx, `SELECT updated_at FROM media_items WHERE id = $1`, ids["alien"]).Scan(&got); err != nil {
		t.Fatal(err)
	}
	if got.Equal(stamp) {
		t.Fatal("een echte wijziging zette updated_at niet")
	}
}

func TestApplyMetadataRespectsFieldPrecedence(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)

	err := store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{
		Summary: "Eerste tekst", Genres: []string{"Horror"}, ContentRating: "16"})
	if err != nil {
		t.Fatal(err)
	}
	openGenreGate(t, ctx, pool)
	it, err := store.Item(ctx, ids["alien"])
	if err != nil {
		t.Fatal(err)
	}
	if it.Summary == nil || *it.Summary != "Eerste tekst" || len(it.Genres) != 1 || it.ContentRating == nil || *it.ContentRating != "16" {
		t.Fatalf("velden niet gezet: %+v", it)
	}

	// Dezelfde bron mag verversen.
	if err := store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{Summary: "Tweede tekst"}); err != nil {
		t.Fatal(err)
	}
	// Een veld dat een bron met voorrang zette blijft staan.
	if _, err := pool.Exec(ctx, `UPDATE media_items SET summary = 'Handmatig', metadata_sources = '{"summary":"manual"}' WHERE id = $1`, ids["alien"]); err != nil {
		t.Fatal(err)
	}
	if err := store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{Summary: "Derde tekst", Genres: []string{"Sciencefiction"}}); err != nil {
		t.Fatal(err)
	}
	it, _ = store.Item(ctx, ids["alien"])
	if *it.Summary != "Handmatig" {
		t.Fatalf("de handmatige samenvatting is overschreven: %q", *it.Summary)
	}
	if len(it.Genres) != 1 || it.Genres[0] != "Sciencefiction" {
		t.Fatalf("een vrij veld hoort wel ververst te worden: %v", it.Genres)
	}
}

func TestProviderArtworkFillsOnlyWhereDiskHasNothing(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)

	posterID := id.New()
	if err := store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{
		ID: posterID, ItemID: ids["alien"], Kind: "poster", Provider: "tmdb",
		SourceRef: "/p.jpg", FileName: posterID.String() + ".jpg", SHA256: "aa"}); err != nil {
		t.Fatal(err)
	}
	it, _ := store.Item(ctx, ids["alien"])
	if it.PosterID == nil || *it.PosterID != posterID {
		t.Fatalf("de cache-poster ontbreekt: %+v", it.PosterID)
	}

	file, libraryID, err := store.ProviderArtworkFile(ctx, posterID, "/cache")
	if err != nil || file.Source.Path() != "/cache/artwork/"+posterID.String()+".jpg" || libraryID == id.Nil {
		t.Fatalf("ProviderArtworkFile = %+v %v %v", file, libraryID, err)
	}

	// Een vervanging met andere bytes loopt op, gelijke bytes niet.
	_ = store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{ID: posterID, ItemID: ids["alien"], Kind: "poster",
		Provider: "tmdb", SourceRef: "/p.jpg", FileName: posterID.String() + ".jpg", SHA256: "aa"})
	a, _, _ := store.GetProviderArtwork(ctx, ids["alien"], "poster", "tmdb")
	if a.Generation != 1 {
		t.Fatalf("generation %d bij gelijke bytes, verwacht 1", a.Generation)
	}
	_ = store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{ID: posterID, ItemID: ids["alien"], Kind: "poster",
		Provider: "tmdb", SourceRef: "/q.jpg", FileName: posterID.String() + ".jpg", SHA256: "bb"})
	a, _, _ = store.GetProviderArtwork(ctx, ids["alien"], "poster", "tmdb")
	if a.Generation != 2 {
		t.Fatalf("generation %d bij nieuwe bytes, verwacht 2", a.Generation)
	}

	// Een poster naast de media wint.
	var loc id.ID
	if err := pool.QueryRow(ctx, `SELECT id FROM libraries LIMIT 1`).Scan(&loc); err != nil {
		t.Fatal(err)
	}
	sl := id.New()
	_, _ = pool.Exec(ctx, `INSERT INTO storage_locations (id, library_id, root_path) VALUES ($1, $2, '/m')`, sl, loc)
	diskPoster := id.New()
	if _, err := pool.Exec(ctx, `
		INSERT INTO media_files (id, storage_location_id, relative_path, role, item_id, artwork_kind, size_bytes, mtime_unix)
		VALUES ($1, $2, 'Alien/poster.jpg', 'artwork', $3, 'poster', 10, 1)`, diskPoster, sl, ids["alien"]); err != nil {
		t.Fatal(err)
	}
	it, _ = store.Item(ctx, ids["alien"])
	if it.PosterID == nil || *it.PosterID != diskPoster {
		t.Fatalf("de poster van schijf hoort te winnen, kreeg %v", it.PosterID)
	}
	if hasPoster, hasBackdrop, _ := store.LocalArtwork(ctx, ids["alien"]); !hasPoster || hasBackdrop {
		t.Fatalf("LocalArtwork = %v %v", hasPoster, hasBackdrop)
	}
}

func TestFailedAndMatchedWithArtworkRetryComeBackWhenDue(t *testing.T) {
	store, ctx, ids, _ := metadataFixture(t)
	past := time.Now().Add(-time.Minute)
	future := time.Now().Add(time.Hour)

	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["alien"], Provider: "tmdb", State: catalog.CandidateFailed, NextAttempt: &past})
	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["heat"], Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "949", NextAttempt: &future})
	// Een voltooid item vraagt echte publicatie; SaveCandidate is onbewezen intentie.
	d := catalog.MetadataDetails{}
	if err := store.CommitMetadata(ctx, catalog.MetadataTarget{ID: ids["show"]}, catalog.MetadataCandidate{ItemID: ids["show"], Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "1", Pass: 1}, &d, nil, nil); err != nil {
		t.Fatal(err)
	}

	due, err := store.MetadataDue(ctx, "tmdb", 1, nil, 10)
	if err != nil || len(due) != 1 || due[0].ID != ids["alien"] {
		t.Fatalf("alleen de verlopen failed hoort terug te komen, kreeg %+v (%v)", due, err)
	}
	if n, _ := store.CandidateAttempts(ctx, ids["alien"]); n != 1 {
		t.Fatalf("attempts %d, verwacht 1", n)
	}
}

func TestDropProviderArtworkPutsTheItemBackInTheQueue(t *testing.T) {
	store, ctx, ids, _ := metadataFixture(t)
	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["alien"], Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "348"})
	artID := id.New()
	_ = store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{ID: artID, ItemID: ids["alien"], Kind: "poster",
		Provider: "tmdb", SourceRef: "/p.jpg", FileName: artID.String() + ".jpg", SHA256: "a"})

	if rows, _ := store.ListProviderArtwork(ctx); len(rows) != 1 {
		t.Fatalf("ListProviderArtwork gaf %d rijen", len(rows))
	}
	if err := store.DropProviderArtwork(ctx, artID); err != nil {
		t.Fatal(err)
	}
	if err := store.DropProviderArtwork(ctx, artID); err != nil {
		t.Fatalf("een tweede keer droppen hoort geen fout te zijn: %v", err)
	}
	due, _ := store.MetadataDue(ctx, "tmdb", 1, nil, 10)
	found := false
	for _, d := range due {
		found = found || d.ID == ids["alien"]
	}
	if !found {
		t.Fatal("het item staat na het droppen niet aan de beurt")
	}
}

func TestRaisingThePassKeepsAmbiguityAndPublishedIdentity(t *testing.T) {
	store, ctx, ids, _ := metadataFixture(t)
	d := catalog.MetadataDetails{}
	for _, k := range []string{"alien", "heat"} {
		item := ids[k]
		if err := store.CommitMetadata(ctx, catalog.MetadataTarget{ID: item}, catalog.MetadataCandidate{ItemID: item, Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "1", Pass: 1}, &d, nil, nil); err != nil {
			t.Fatal(err)
		}
	}
	if err := store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["show"], Provider: "tmdb", State: catalog.CandidateAmbiguous, Pass: 1}); err != nil {
		t.Fatal(err)
	}
	if due, err := store.MetadataDue(ctx, "tmdb", 1, nil, 10); err != nil || len(due) != 0 {
		t.Fatalf("bewezen pass 1: %+v %v", due, err)
	}
	due, err := store.MetadataDue(ctx, "tmdb", 2, nil, 10)
	if err != nil || len(due) != 2 {
		t.Fatalf("pass 2 mag ambigu niet kiezen: %+v %v", due, err)
	}
	for _, target := range due {
		if target.ID == ids["alien"] {
			if err := store.CommitMetadata(ctx, target, catalog.MetadataCandidate{ItemID: target.ID, Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "1", Pass: 2}, &d, nil, nil); err != nil {
				t.Fatal(err)
			}
		}
	}
	if due, err = store.MetadataDue(ctx, "tmdb", 2, nil, 10); err != nil || len(due) != 1 || due[0].ID != ids["heat"] {
		t.Fatalf("herpublicatie niet begrensd: %+v %v", due, err)
	}
}

func TestSidecarRanksBelowTheProviderAndPeopleAreStored(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)

	// De .nfo gaat eerst: zet de velden die er nog niet zijn.
	if err := store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, catalog.MetadataDetails{
		Summary: "Engels", Genres: []string{"Horror"},
		People: []catalog.Person{{Name: "Sigourney Weaver", Role: "actor"}}}); err != nil {
		t.Fatal(err)
	}
	// De provider overschrijft hem: hogere rang.
	if err := store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{Summary: "Nederlands"}); err != nil {
		t.Fatal(err)
	}
	// Een latere .nfo-ronde raakt de providerwaarde niet meer aan.
	if err := store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, catalog.MetadataDetails{Summary: "Engels, opnieuw"}); err != nil {
		t.Fatal(err)
	}
	openGenreGate(t, ctx, pool)
	it, _ := store.Item(ctx, ids["alien"])
	if *it.Summary != "Nederlands" {
		t.Fatalf("samenvatting %q; de provider hoort te winnen van de .nfo", *it.Summary)
	}
	if len(it.Genres) != 1 || len(it.People) != 1 || it.People[0].Name != "Sigourney Weaver" {
		t.Fatalf("genres %v mensen %+v; wat de provider niet zet blijft van de .nfo", it.Genres, it.People)
	}
}

func TestMetadataDueCarriesTheMediaPathForSidecars(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)
	sl, ver, file := id.New(), id.New(), id.New()
	var lib id.ID
	_ = pool.QueryRow(ctx, `SELECT id FROM libraries LIMIT 1`).Scan(&lib)
	mustExec := func(q string, a ...any) {
		t.Helper()
		if _, err := pool.Exec(ctx, q, a...); err != nil {
			t.Fatal(err)
		}
	}
	mustExec(`INSERT INTO storage_locations (id, library_id, root_path) VALUES ($1, $2, '/m')`, sl, lib)
	mustExec(`INSERT INTO media_versions (id, item_id, grouping_key, container, duration_ms) VALUES ($1, $2, 'v', 'mkv', 1000)`, ver, ids["alien"])
	mustExec(`INSERT INTO media_files (id, storage_location_id, relative_path, role, version_id, size_bytes, mtime_unix)
		VALUES ($1, $2, 'Alien (1979)/Alien (1979).mkv', 'media', $3, 1, 1)`, file, sl, ver)

	due, err := store.MetadataDue(ctx, "tmdb", 1, nil, 10)
	if err != nil {
		t.Fatal(err)
	}
	for _, d := range due {
		if d.ID == ids["alien"] && (d.MediaRoot != "/m" || d.MediaPath != "Alien (1979)/Alien (1979).mkv") {
			t.Fatalf("pad ontbreekt: %+v", d)
		}
	}
}

// De dekkingspoort van B2: genres alleen in een bibliotheek die er genoeg van heeft.
func TestGenresStayHiddenBelowTheCoverageGate(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)
	// Drie titels (alien, heat, show), genres bij één: 33 procent, onder de 80.
	if err := store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{
		Summary: "tekst", Genres: []string{"Horror"}}); err != nil {
		t.Fatal(err)
	}
	it, _ := store.Item(ctx, ids["alien"])
	if len(it.Genres) != 0 {
		t.Fatalf("genres %v zichtbaar bij een dekking van een derde", it.Genres)
	}
	if it.Summary == nil {
		t.Fatal("de poort hoort alleen genres te verbergen, geen samenvatting")
	}

	lib, _ := store.Libraries(ctx)
	cov, err := store.MetadataCoverage(ctx, lib[0].ID)
	if err != nil || cov.Items != 3 || cov.WithGenres != 1 || cov.GateMet || cov.Threshold != 0.8 {
		t.Fatalf("dekking %+v %v", cov, err)
	}

	// Bij volle dekking gaat de poort open; de uitslag staat kort in een cache, dus
	// een nieuwe store (zoals na een herstart) meet opnieuw.
	openGenreGate(t, ctx, pool)
	fresh := catalog.NewStore(pool)
	it, _ = fresh.Item(ctx, ids["alien"])
	if len(it.Genres) != 1 || it.Genres[0] != "Horror" {
		t.Fatalf("genres %v bij volle dekking", it.Genres)
	}
	cov, _ = fresh.MetadataCoverage(ctx, lib[0].ID)
	if !cov.GateMet || cov.Ratio != 1 {
		t.Fatalf("dekking %+v", cov)
	}
}

func TestCoverageCountsSidecarContributionAndIsNotFoundForAnUnknownLibrary(t *testing.T) {
	store, ctx, ids, _ := metadataFixture(t)
	if _, err := store.MetadataCoverage(ctx, id.New()); !errors.Is(err, catalog.ErrNotFound) {
		t.Fatalf("onbekende bibliotheek gaf %v", err)
	}
	_ = store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, catalog.MetadataDetails{
		People: []catalog.Person{{Name: "X", Role: "actor"}}})
	_ = store.ApplyMetadata(ctx, ids["heat"], "tmdb", catalog.MetadataDetails{Summary: "s"})
	lib, _ := store.Libraries(ctx)
	cov, _ := store.MetadataCoverage(ctx, lib[0].ID)
	if cov.WithSidecar != 1 || cov.WithSummary != 1 {
		t.Fatalf("with_sidecar %d with_summary %d; verwacht 1 en 1", cov.WithSidecar, cov.WithSummary)
	}
}

func TestManualMatchRejectAndAttention(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)

	// Alleen films en series: een seizoen kent geen providermatch.
	if err := store.SetManualMatch(ctx, ids["season"], "tmdb", "1"); !errors.Is(err, catalog.ErrNotFound) {
		t.Fatalf("seizoen gaf %v, verwacht ErrNotFound", err)
	}
	if err := store.SetManualMatch(ctx, id.New(), "tmdb", "1"); !errors.Is(err, catalog.ErrNotFound) {
		t.Fatalf("onbekend item gaf %v", err)
	}

	// Een ambigue titel met alternatieven staat in de aandachtslijst.
	_ = store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: ids["alien"], Provider: "tmdb", State: catalog.CandidateAmbiguous, Pass: 3,
		Details: &catalog.MetadataDetails{Alternatives: []catalog.Alternative{{ExternalID: "348", Title: "Alien", Year: 1979}}}})
	items, total, err := store.MetadataAttention(ctx, 10)
	if err != nil || total != 1 || len(items) != 1 || len(items[0].Alternatives) != 1 || items[0].Alternatives[0].ExternalID != "348" {
		t.Fatalf("aandacht %+v %d %v", items, total, err)
	}

	// De keuze van een beheerder zet het item aan de beurt met zijn id.
	if err := store.SetManualMatch(ctx, ids["alien"], "tmdb", "348"); err != nil {
		t.Fatal(err)
	}
	due, _ := store.MetadataDue(ctx, "tmdb", 3, nil, 10)
	var got *catalog.MetadataTarget
	for i := range due {
		if due[i].ID == ids["alien"] {
			got = &due[i]
		}
	}
	if got == nil || got.ManualExternalID != "348" {
		t.Fatalf("handmatige keuze niet aan de beurt of zonder id: %+v", due)
	}
	if _, total, _ := store.MetadataAttention(ctx, 10); total != 0 {
		t.Fatalf("een gekozen titel hoort niet meer in de aandachtslijst, total %d", total)
	}

	// Afwijzen haalt de providervelden en -afbeeldingen weg en laat een sidecar staan.
	_ = store.ApplyMetadata(ctx, ids["alien"], "tmdb", catalog.MetadataDetails{Summary: "provider", ContentRating: "16"})
	_ = store.ApplyMetadata(ctx, ids["alien"], catalog.SourceNFO, catalog.MetadataDetails{
		People: []catalog.Person{{Name: "Weaver", Role: "actor"}}})
	artID := id.New()
	_ = store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{ID: artID, ItemID: ids["alien"], Kind: "poster", Provider: "tmdb",
		SourceRef: "/p.jpg", FileName: artID.String() + ".jpg", SHA256: "x"})

	files, err := store.RejectMatch(ctx, ids["alien"], "tmdb")
	if err != nil || len(files) != 1 || files[0] != artID.String()+".jpg" {
		t.Fatalf("RejectMatch gaf %v %v", files, err)
	}
	var summary, rating *string
	var people []byte
	_ = pool.QueryRow(ctx, `SELECT summary, content_rating, people FROM media_items WHERE id = $1`, ids["alien"]).Scan(&summary, &rating, &people)
	if summary != nil || rating != nil || len(people) == 0 {
		t.Fatalf("na afwijzen: samenvatting %v kijkwijzer %v cast %s", summary, rating, people)
	}
	if rows, _ := store.ListProviderArtwork(ctx); len(rows) != 0 {
		t.Fatal("de providerafbeelding is niet verwijderd")
	}
	// Een afgewezen titel komt nooit terug, ook niet bij een hoger rondenummer.
	if due, _ := store.MetadataDue(ctx, "tmdb", 99, nil, 10); func() bool {
		for _, d := range due {
			if d.ID == ids["alien"] {
				return true
			}
		}
		return false
	}() {
		t.Fatal("een afgewezen titel kwam weer aan de beurt")
	}
	if items, _, _ := store.MetadataAttention(ctx, 10); len(items) != 1 || items[0].State != catalog.CandidateRejected {
		t.Fatalf("een afgewezen titel hoort in de lijst te staan om ongedaan te maken: %+v", items)
	}
	// Opnieuw kiezen maakt het ongedaan.
	if err := store.SetManualMatch(ctx, ids["alien"], "tmdb", "348"); err != nil {
		t.Fatal(err)
	}
	if _, total, _ := store.MetadataAttention(ctx, 10); total != 0 {
		t.Fatal("kiezen na afwijzen hoort de afwijzing op te heffen")
	}
}

// Een toekomstige bestaande timestamp bootst klokterugloop na zonder DB-klokwijziging.
// Elke kandidaatwriter moet de duurzame generatie ook dan strikt verhogen.
func TestMetadataGenerationIsMonotoneAndCommitIsAtomic(t *testing.T) {
	store, ctx, ids, pool := metadataFixture(t)
	item := ids["alien"]
	if err := store.SetManualMatch(ctx, item, "tmdb", "1"); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `UPDATE metadata_candidates SET updated_at='2100-01-01' WHERE item_id=$1`, item); err != nil {
		t.Fatal(err)
	}
	artID := id.New()
	if err := store.UpsertProviderArtwork(ctx, catalog.ProviderArtwork{ID: artID, ItemID: item, Kind: "poster", Provider: "tmdb", SourceRef: "old", FileName: "old.jpg", SHA256: "old"}); err != nil {
		t.Fatal(err)
	}
	for _, change := range []func() error{
		func() error { return store.SetManualMatch(ctx, item, "tmdb", "1") },
		func() error {
			return store.SaveCandidate(ctx, catalog.MetadataCandidate{ItemID: item, Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "1"})
		},
		func() error { return store.DropProviderArtwork(ctx, artID) },
		func() error { _, err := store.RejectMatch(ctx, item, "tmdb"); return err },
	} {
		var before, after time.Time
		if err := pool.QueryRow(ctx, `SELECT updated_at FROM metadata_candidates WHERE item_id=$1`, item).Scan(&before); err != nil {
			t.Fatal(err)
		}
		if err := change(); err != nil {
			t.Fatal(err)
		}
		if err := pool.QueryRow(ctx, `SELECT updated_at FROM metadata_candidates WHERE item_id=$1`, item).Scan(&after); err != nil {
			t.Fatal(err)
		}
		if !after.After(before) {
			t.Fatalf("generation niet strikt hoger: %s -> %s", before, after)
		}
	}
	if err := store.SetManualMatch(ctx, item, "tmdb", "2"); err != nil {
		t.Fatal(err)
	}
	targets, err := store.MetadataDue(ctx, "tmdb", 3, nil, 10)
	if err != nil {
		t.Fatal(err)
	}
	var target catalog.MetadataTarget
	for _, v := range targets {
		if v.ID == item {
			target = v
		}
	}
	if target.ID != item {
		t.Fatal("doel ontbreekt")
	}
	candidate := catalog.MetadataCandidate{ItemID: item, Provider: "tmdb", State: catalog.CandidateMatched, ExternalID: "2", Pass: 3}
	details := catalog.MetadataDetails{Summary: "mag niet half publiceren"}
	err = store.CommitMetadata(ctx, target, candidate, &details, nil, []catalog.ProviderArtwork{{ID: id.New(), ItemID: item, Kind: "ongeldig", Provider: "tmdb", SourceRef: "fixture", FileName: "fixture.jpg", SHA256: "fixture"}})
	if err == nil {
		t.Fatal("ongeldig artwork geaccepteerd")
	}
	var summary string
	var generation time.Time
	if err := pool.QueryRow(ctx, `SELECT coalesce(i.summary,''),c.updated_at FROM media_items i JOIN metadata_candidates c ON c.item_id=i.id WHERE i.id=$1`, item).Scan(&summary, &generation); err != nil {
		t.Fatal(err)
	}
	if summary != "" || !generation.Equal(*target.CandidateUpdatedAt) {
		t.Fatal("mislukte commit publiceerde gedeeltelijk")
	}
	if err := store.CommitMetadata(ctx, target, candidate, &details, nil, nil); err != nil {
		t.Fatal(err)
	}
	if err := store.CommitMetadata(ctx, target, candidate, &details, nil, nil); !errors.Is(err, catalog.ErrMetadataSuperseded) {
		t.Fatalf("tweede commit van oude generatie: %v", err)
	}
}
