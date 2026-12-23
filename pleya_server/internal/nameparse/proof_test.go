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
		// Twee afleveringen in één bestand, per schrijfwijze.
		{"Show/Season 1/Show S01E01E02.mkv", true, true},
		{"Show/Season 1/Show S01E01-E02.mkv", true, true},
		{"Show/Season 1/Show.S01E01-02.Titel.mkv", true, true},
		{"Show/Season 1/Show S01E01 - 02.mkv", true, true},
		{"Show/Season 1/Show S01E01.S01E02.mkv", true, true},
		{"Show/Season 1/Show S01E01 S01E02.mkv", true, true},
		{"Show/Season 1/Show S01E01-S01E02.mkv", true, true},
		{"Show/Season 1/Show S01E01 & E02.mkv", true, true},
		{"Show/Season 1/Show S01E01+E02.mkv", true, true},
		{"Show/Season 1/Show S01E01,E02.mkv", true, true},
		{"Show/Season 1/Show S01E01 & 02.mkv", true, true},
		{"Show/Season 1/Show S01E01 en E02.mkv", true, true},
		{"Show/Season 1/Show 1x01-1x02.mkv", true, true},
		{"Show/Season 1/Show 1x01 1x02.mkv", true, true},
		{"Show/Season 1/Show 1x01x02.mkv", true, true},
		{"Show/Season 1/Show 1x01-02.mkv", true, true},
		// Een strak streepje en een lager nummer: bij twijfel dubbel.
		{"Show/Season 1/Show S01E03-01.mkv", true, true},
		{"Show/Season 1/Show 1x01 & 1x02.mkv", true, true},
		{"Show/Season 1/Show - Episode 1-2.mkv", true, true},
		{"Show/Season 1/Show - Episode 1 & 2.mkv", true, true},
		{"Show/Season 1/Show - afl 1 en afl 2.mkv", true, true},
		{"Show/Season 1/Show - Episode 1 - Episode 2.mkv", true, true},
		// Geen tweede aflevering: een kwaliteit, een resolutie, een titel die met
		// een getal begint, of twee delen van één aflevering.
		{"Show/Season 1/Show.S01E01-720p.mkv", true, false},
		{"Show/Season 1/Show.S01E01.1920x1080.mkv", true, false},
		{"Show/Season 1/Show 1x01.1920x1080.mkv", true, false},
		{"Show/Season 2/Show S02E09 - 4 Days Out.mkv", true, false},
		{"Show/Season 1/Show 1x01 - Titel.mkv", true, false},
		{"Show/Season 1/Show - Episode 5 - Titel.mkv", true, false},
		{"Show/Season 1/Show S01E01 - pt1.mkv", true, false},
		{"Show/Season 1/Show S01E01E01.mkv", true, false},
		{"Show/Season 1/Show S01E01 and then.mkv", true, false},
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
