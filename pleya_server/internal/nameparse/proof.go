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
	// Multi: het bestand bevat meer dan één aflevering (S01E01E02, S01E01-E02,
	// S01E01-02). ParseEpisode houdt daar het eerste nummer van over.
	Multi bool
}

var (
	extraEpisodeRe = regexp.MustCompile(`(?i)e(\d{1,4})`)
	// "S01E01-02": een tweede nummer zonder E. Een getal dat aan letters vastzit
	// (720p) telt niet.
	episodeRangeRe = regexp.MustCompile(`^[\s._]*-[\s._]*(\d{1,4})(?:[^\pL\pN]|$)`)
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
		for _, e := range extraEpisodeRe.FindAllStringSubmatch(stack[m[5]:m[1]], -1) {
			if n, err := strconv.Atoi(e[1]); err == nil && n != first {
				p.Multi = true
			}
		}
		if r := episodeRangeRe.FindStringSubmatch(stack[m[1]:]); r != nil {
			if n, err := strconv.Atoi(r[1]); err == nil && n > first {
				p.Multi = true
			}
		}
	} else if m := altEpRe.FindStringSubmatch(stack); m != nil {
		fileSeason, _ = strconv.Atoi(m[1])
		numbered = true
	} else if markerRe.MatchString(stack) {
		numbered = true
		if sm := seasonNameRe.FindStringSubmatch(stack); sm != nil {
			fileSeason, _ = strconv.Atoi(sm[1])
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
