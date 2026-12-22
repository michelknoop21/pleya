package api

import (
	"encoding/json"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De mapper zet de nieuwe velden onder hun contractnaam op de lijn, en null waar
// het domein niets weet. external_ids van een aflevering blijft null: het eigen
// nummer staat in een eigen veld.
func TestMapItemCarriesEpisodeFactsSizeBitrateAndHDR(t *testing.T) {
	tmdb, date, dovi, bitrate, index := 62085, "2008-01-20", 8, int64(12_000_000), 0
	known := catalog.Item{ID: id.New(), Kind: "episode", Title: "Pilot",
		EpisodeExternalIDs: catalog.ExternalIDs{TMDB: &tmdb}, AirDate: &date, EpisodeFactsBasis: catalog.EpisodeBasisPosition,
		Versions: []catalog.Version{{ID: id.New(), Container: "mkv", FileCount: 1, SizeBytes: 4_200_000_000, BitrateBps: &bitrate,
			Streams: []catalog.Stream{{ID: id.New(), Kind: "video", Index: &index, Codec: "hevc", ColorTransfer: "smpte2084", DoviProfile: &dovi}}}}}
	unknown := catalog.Item{ID: id.New(), Kind: "episode", Title: "Twee",
		Versions: []catalog.Version{{ID: id.New(), Container: "mkv", FileCount: 1, SizeBytes: 0,
			Streams: []catalog.Stream{{ID: id.New(), Kind: "video", Index: &index, Codec: "h264"}}}}}

	decode := func(it catalog.Item) map[string]any {
		t.Helper()
		raw, err := json.Marshal(mapItem(it))
		if err != nil {
			t.Fatal(err)
		}
		var out map[string]any
		if err := json.Unmarshal(raw, &out); err != nil {
			t.Fatal(err)
		}
		return out
	}

	got := decode(known)
	if ids, _ := got["episode_external_ids"].(map[string]any); ids == nil || ids["tmdb"] != float64(62085) {
		t.Errorf("episode_external_ids = %v", got["episode_external_ids"])
	}
	if got["air_date"] != "2008-01-20" {
		t.Errorf("air_date = %v", got["air_date"])
	}
	if got["episode_facts_basis"] != "position" {
		t.Errorf("episode_facts_basis = %v", got["episode_facts_basis"])
	}
	if got["external_ids"] != nil || got["applied_external_ids"] != nil {
		t.Errorf("een aflevering draagt geen external_ids: %v %v", got["external_ids"], got["applied_external_ids"])
	}
	version := got["versions"].([]any)[0].(map[string]any)
	if version["size_bytes"] != float64(4_200_000_000) || version["bitrate_bps"] != float64(12_000_000) {
		t.Errorf("size_bytes %v bitrate_bps %v", version["size_bytes"], version["bitrate_bps"])
	}
	video := version["video_streams"].([]any)[0].(map[string]any)
	if video["color_transfer"] != "smpte2084" || video["dovi_profile"] != float64(8) {
		t.Errorf("color_transfer %v dovi_profile %v", video["color_transfer"], video["dovi_profile"])
	}

	got = decode(unknown)
	version = got["versions"].([]any)[0].(map[string]any)
	video = version["video_streams"].([]any)[0].(map[string]any)
	for name, v := range map[string]any{
		"episode_external_ids": got["episode_external_ids"], "air_date": got["air_date"],
		"episode_facts_basis": got["episode_facts_basis"],
		// Nul bytes is geen grootte om mee te vergelijken.
		"size_bytes":  version["size_bytes"],
		"bitrate_bps": version["bitrate_bps"], "color_transfer": video["color_transfer"], "dovi_profile": video["dovi_profile"],
	} {
		if v != nil {
			t.Errorf("%s hoort null te zijn zolang de server het niet weet, kreeg %v", name, v)
		}
	}
	for _, name := range []string{"episode_external_ids", "air_date", "episode_facts_basis"} {
		if _, present := got[name]; !present {
			t.Errorf("%s ontbreekt; onbekend is null, niet afwezig", name)
		}
	}
}
