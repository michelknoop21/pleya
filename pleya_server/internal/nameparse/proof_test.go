package nameparse

import "testing"

func TestProveEpisode(t *testing.T) {
	cases := []struct {
		path     string
		explicit bool
		multi    bool
	}{
		{"Firefly/Season 1/S01E01 - Serenity.mkv", true, false},
		{"Firefly/S01E01 - Serenity.mkv", true, false},
		{"Firefly/Season 1/Firefly - 1x02.mkv", true, false},
		{"Show/Season 2/Show - Episode 5.mkv", true, false},
		{"Show/Show - Seizoen 2 - afl 5.mkv", true, false},
		// Seizoen 1 is hier een aanname van ParseEpisode.
		{"Pippi Langkous/Pippi Langkous (Afl 2).mkv", false, false},
		// Naam en map spreken elkaar tegen.
		{"Show/Season 3/Show S01E02.mkv", false, false},
		{"Show/Specials/Show S01E02.mkv", false, false},
		// Twee afleveringen in één bestand, in drie schrijfwijzen.
		{"Show/Season 1/Show S01E01E02.mkv", true, true},
		{"Show/Season 1/Show S01E01-E02.mkv", true, true},
		{"Show/Season 1/Show.S01E01-02.Titel.mkv", true, true},
		// Geen tweede aflevering: een kwaliteit, of twee delen van één aflevering.
		{"Show/Season 1/Show.S01E01-720p.mkv", true, false},
		{"Show/Season 1/Show S01E01 - pt1.mkv", true, false},
		{"Show/Season 1/Show S01E01E01.mkv", true, false},
		// Geen nummer: er valt niets te bewijzen.
		{"Show/Season 1/Losse download.mkv", false, false},
	}
	for _, c := range cases {
		got := ProveEpisode(c.path)
		if got.Explicit != c.explicit || got.Multi != c.multi {
			t.Errorf("ProveEpisode(%q) = %+v, verwacht explicit=%v multi=%v", c.path, got, c.explicit, c.multi)
		}
	}
}
