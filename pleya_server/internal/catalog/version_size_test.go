package catalog_test

import (
	"context"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

// De grootte van een versie is de som van precies de bestanden die file_count
// telt: aanwezige mediabestanden. Een verdwenen deel, een ondertitel en een
// andere versie tellen niet mee.
func TestVersionSizeIsTheSumOfItsPresentMediaFiles(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatal(err)
	}
	store := catalog.NewStore(pool)
	libs, err := store.SyncLibraries(ctx, []catalog.LibrarySpec{{Slug: "films", Title: "Films", Kind: "movies"}})
	if err != nil {
		t.Fatal(err)
	}
	movie, _, err := store.ResolveItem(ctx, catalog.ItemRef{LibraryID: libs[0].ID, Kind: "movie", GroupingKey: "alien", Title: "Alien"})
	if err != nil {
		t.Fatal(err)
	}
	exec := func(q string, a ...any) {
		t.Helper()
		if _, err := pool.Exec(ctx, q, a...); err != nil {
			t.Fatal(err)
		}
	}
	sl, single, stacked := id.New(), id.New(), id.New()
	exec(`INSERT INTO storage_locations (id, library_id, root_path) VALUES ($1, $2, '/m')`, sl, libs[0].ID)
	exec(`INSERT INTO media_versions (id, item_id, grouping_key, container, duration_ms) VALUES ($1, $3, 'a', 'mkv', 1000), ($2, $3, 'b', 'mkv', 1000)`, single, stacked, movie)
	file := func(version id.ID, path, role string, part int, size int64, missing bool) {
		t.Helper()
		exec(`INSERT INTO media_files (id, storage_location_id, relative_path, role, version_id, part_index, size_bytes, mtime_unix, missing_since)
			VALUES ($1, $2, $3, $4, $5, $6, $7, 1, CASE WHEN $8 THEN now() END)`, id.New(), sl, path, role, version, part, size, missing)
	}
	file(single, "Alien/Alien.mkv", "media", 0, 5_000_000_000, false)
	file(single, "Alien/Alien.nl.srt", "subtitle", 0, 40_000, false)
	file(stacked, "Alien/Alien - cd1.mkv", "media", 0, 700, false)
	file(stacked, "Alien/Alien - cd2.mkv", "media", 1, 300, false)
	file(stacked, "Alien/Alien - cd3.mkv", "media", 2, 9_000, true)

	it, err := store.Item(ctx, movie)
	if err != nil {
		t.Fatal(err)
	}
	got := map[id.ID]catalog.Version{}
	for _, v := range it.Versions {
		got[v.ID] = v
	}
	if v := got[single]; v.FileCount != 1 || v.SizeBytes != 5_000_000_000 {
		t.Errorf("enkel bestand: file_count %d size %d, verwacht 1 en 5000000000", v.FileCount, v.SizeBytes)
	}
	if v := got[stacked]; v.FileCount != 2 || v.SizeBytes != 1000 {
		t.Errorf("twee aanwezige delen: file_count %d size %d, verwacht 2 en 1000", v.FileCount, v.SizeBytes)
	}
}
