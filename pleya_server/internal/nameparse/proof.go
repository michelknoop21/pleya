package nameparse

import (
	"path"
	"regexp"
	"strconv"
	"strings"
)

// EpisodeProof zegt hoe hard een pad de plek van een aflevering maakt. ParseEpisode
// levert altijd een seizoen en een nummer, ook waar het pad er maar één noemt of er
// meer dan één noemt; voor de catalogus is dat goed genoeg, voor een extern nummer
// niet. De metadataronde hangt een providernummer alleen aan een aflevering waarvan
// elk mediabestand Explicit is en niet Multi.
type EpisodeProof struct {
	// Explicit: het pad noemt seizoen én nummer zelf, en spreekt zichzelf niet tegen.
	// Niet bij "afl 10" zonder seizoen (seizoen 1 is daar een aanname) en niet bij
	// S01E02 in een map "Season 3".
	Explicit bool
	// Multi: de naam noemt meer dan één aflevering. ParseEpisode houdt daar het
	// eerste nummer van over. Bij twijfel waar: een onterecht "dubbel" kost alleen
	// een providernummer, een gemiste dubbele aflevering geeft een fout nummer.
	Multi bool
}

// Wat er na het eerste afleveringsnummer kan volgen als de naam een tweede
// aflevering noemt. Elke vorm staat met een voorbeeld in proof_test.go.
var (
	// "E02" in de keten die episodeRe al meeneemt: S01E01E02, S01E01-E02.
	chainedEpisodeRe = regexp.MustCompile(`(?i)e(\d{1,4})`)
	// Een tweede volledige SxxEyy verderop: S01E01.S01E02, S01E01-S01E02, S01E01 S01E02.
	laterEpisodeRe = regexp.MustCompile(`(?i)s(\d{1,3})[\s._-]*e(\d{1,4})`)
	// Een tweede volledige NxM verderop: 1x01-1x02, 1x01 1x02. De rand houdt een
	// resolutie als 1920x1080 erbuiten.
	laterAltRe = regexp.MustCompile(`(?i)(?:^|[^a-z0-9])(\d{1,3})x(\d{1,4})(?:[^0-9]|$)`)
	// "1x01x02".
	chainedAltRe = regexp.MustCompile(`(?i)^x(\d{1,4})(?:[^0-9]|$)`)
	// Een streepje zonder spaties en dan een getal: S01E01-02, 1x01-02, Episode 1-2.
	// Een getal dat aan letters vastzit (720p) telt niet.
	tightRangeRe = regexp.MustCompile(`^-(\d{1,4})(?:[^\pL\pN]|$)`)
	// Een streepje met ruimte eromheen: "S01E01 - 02". Daar begint ook een titel
	// ("S02E09 - 4 Days Out"), dus alleen een hoger nummer telt.
	looseRangeRe = regexp.MustCompile(`^[\s._]*-[\s._]*(\d{1,4})(?:[^\pL\pN]|$)`)
	// Een voegteken of voegwoord en dan een nummer, met of zonder E of "afl":
	// S01E01 & E02, S01E01+E02, S01E01,E02, Episode 1 & 2, afl 1 en afl 2.
	joinedRe = regexp.MustCompile(`(?i)^[\s._]*(?:[&+,]|en[\s._]|and[\s._])[\s._]*(?:e|(?:aflevering|afl|episode|ep)[\s._-]*)?(\d{1,4})(?:[^\pL\pN]|$)`)
)

// ProveEpisode leest hetzelfde pad als ParseEpisode.
func ProveEpisode(relPath string) EpisodeProof {
	dir, file := path.Split(relPath)
	stack, _ := splitPart(strings.TrimSuffix(file, path.Ext(file)))

	var p EpisodeProof
	fileSeason, numbered := -1, false
	if m := episodeRe.FindStringSubmatchIndex(stack); m != nil {
		fileSeason, _ = strconv.Atoi(stack[m[2]:m[3]])
		first, _ := strconv.Atoi(stack[m[4]:m[5]])
		numbered = true
		for _, e := range chainedEpisodeRe.FindAllStringSubmatch(stack[m[5]:m[1]], -1) {
			if n, err := strconv.Atoi(e[1]); err == nil && n != first {
				p.Multi = true
			}
		}
		for _, e := range laterEpisodeRe.FindAllStringSubmatch(stack[m[1]:], -1) {
			s, _ := strconv.Atoi(e[1])
			if n, err := strconv.Atoi(e[2]); err == nil && (n != first || s != fileSeason) {
				p.Multi = true
			}
		}
		if secondNumber(stack[m[1]:], first) {
			p.Multi = true
		}
	} else if m := altEpRe.FindStringSubmatchIndex(stack); m != nil {
		fileSeason, _ = strconv.Atoi(stack[m[2]:m[3]])
		first, _ := strconv.Atoi(stack[m[4]:m[5]])
		numbered = true
		rest := stack[m[5]:]
		if c := chainedAltRe.FindStringSubmatch(rest); c != nil {
			if n, err := strconv.Atoi(c[1]); err == nil && n != first {
				p.Multi = true
			}
		}
		for _, e := range laterAltRe.FindAllStringSubmatch(rest, -1) {
			s, _ := strconv.Atoi(e[1])
			if n, err := strconv.Atoi(e[2]); err == nil && (n != first || s != fileSeason) {
				p.Multi = true
			}
		}
		if secondNumber(rest, first) {
			p.Multi = true
		}
	} else if m := markerRe.FindStringSubmatchIndex(stack); m != nil {
		first, _ := strconv.Atoi(stack[m[2]:m[3]])
		numbered = true
		if sm := seasonNameRe.FindStringSubmatch(stack); sm != nil {
			fileSeason, _ = strconv.Atoi(sm[1])
		}
		rest := stack[m[3]:]
		// Een tweede "afl N" verderop in de naam.
		for _, e := range markerRe.FindAllStringSubmatch(rest, -1) {
			if n, err := strconv.Atoi(e[1]); err == nil && n != first {
				p.Multi = true
			}
		}
		if secondNumber(rest, first) {
			p.Multi = true
		}
	}
	if !numbered {
		return p
	}

	dirSeason := -1
	segments := splitSegments(dir)
	if i := len(segments) - 1; i >= 0 {
		if m := seasonDirRe.FindStringSubmatch(segments[i]); m != nil {
			dirSeason, _ = strconv.Atoi(m[1])
		} else if i > 0 && (strings.EqualFold(segments[i], "specials") || strings.EqualFold(segments[i], "extras")) {
			dirSeason = 0
		}
	}
	switch {
	case fileSeason < 0 && dirSeason < 0:
		// Alleen een nummer: het seizoen is geraden.
	case fileSeason >= 0 && dirSeason >= 0 && fileSeason != dirSeason:
		// Naam en map noemen een ander seizoen.
	default:
		p.Explicit = true
	}
	return p
}

// secondNumber kijkt of rest, wat direct achter het eerste afleveringsnummer
// staat, met een tweede nummer begint.
func secondNumber(rest string, first int) bool {
	differs := func(m []string) bool {
		if m == nil {
			return false
		}
		n, err := strconv.Atoi(m[1])
		return err == nil && n != first
	}
	if differs(tightRangeRe.FindStringSubmatch(rest)) || differs(joinedRe.FindStringSubmatch(rest)) {
		return true
	}
	if m := looseRangeRe.FindStringSubmatch(rest); m != nil {
		if n, err := strconv.Atoi(m[1]); err == nil && n > first {
			return true
		}
	}
	return false
}
