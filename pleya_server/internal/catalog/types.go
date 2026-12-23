// Package catalog is de opslaglaag van de bibliotheek.
//
// Het domeinmodel volgt hoofdstuk 7.1: een item is niet een bestand. Een film
// die in 1080p en in 4K op schijf staat is één item met twee versies, en een
// versie die over twee bestanden is gesplitst is één versie met twee bestanden.
// Een pad is nooit een identiteit; een item dat verhuist houdt zijn id, want
// alleen de bestandsrij verandert.
package catalog

import (
	"time"

	"github.com/edde746/plezy/pleya_server/internal/ffprobe"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// LibraryManaged zegt wie een bibliotheek onderhoudt (S2.1).
type LibraryManaged string

const (
	// ManagedConfig: overschreven door PLEYA_SERVER_LIBRARIES bij elke sync.
	ManagedConfig LibraryManaged = "config"
	// ManagedDB: alleen door de API (S2.2), en met rust gelaten door de config-sync.
	ManagedDB LibraryManaged = "db"
)

// Library is één bibliotheek.
type Library struct {
	ID        id.ID
	Slug      string
	Title     string
	Kind      string // movies of shows
	ItemCount int

	Managed             LibraryManaged
	ScanIntervalSeconds *int
	ScanOnStart         bool

	// SkippedRoots vult alleen SyncLibraries: roots uit de .env-regel die van
	// een db-bibliotheek zijn (S2.7) of binnen of boven een root van een
	// db-bibliotheek liggen (S2.8), en daarom niet aan deze bibliotheek
	// gehangen zijn. Het opstarten logt ze.
	SkippedRoots []string
}

// StorageLocation is één geconfigureerde root van een bibliotheek.
type StorageLocation struct {
	ID           id.ID
	LibraryID    id.ID
	RootPath     string
	FSType       string
	InodeTrusted bool
	TrustSource  string
}

// FileRole zegt wat voor bestand een rij beschrijft.
type FileRole string

const (
	RoleMedia    FileRole = "media"
	RoleSubtitle FileRole = "subtitle"
	RoleArtwork  FileRole = "artwork"
)

// File is één pad op schijf met zijn verandersdetectie.
type File struct {
	ID                id.ID
	StorageLocationID id.ID
	RelativePath      string
	Role              FileRole
	AuxiliaryKind     string
	VersionID         *id.ID
	ItemID            *id.ID
	PartIndex         int
	ArtworkKind       string

	SizeBytes  int64
	MtimeUnix  int64
	Inode      *int64
	Signature  string
	Generation int64

	ProbeAttempts int
	LastProbeAt   *time.Time

	MissingSince *time.Time
}

// IsAttached zegt of dit bestand aan een versie of een item hangt.
//
// Een net ontdekt bestand hangt nergens aan, en een sidecar waarvan de eigenaar
// nog niet gescand was ook niet. Dat is een tussenstand en geen fout: de
// volgende ronde krijgt hem alsnog te pakken.
func (f *File) IsAttached() bool { return f.VersionID != nil || f.ItemID != nil }

// Item is één rij uit media_items, zonder zijn versies.
type Item struct {
	ID        id.ID
	LibraryID id.ID
	ParentID  *id.ID
	Kind      string
	Title     string
	SortTitle string
	Year      *int
	Index     *int
	AddedAt   time.Time

	// Beschrijvende velden (0013); leeg zolang niemand ze gezet heeft.
	Summary       *string
	ContentRating *string
	Genres        []string
	People        []Person

	// ExternalIDs zijn de providernummers die een gematchte provider (S22) bij
	// dit item heeft vastgelegd. Alleen een match met state 'matched' levert er
	// een; ambigu, niet gevonden, mislukt en afgewezen leveren er geen. Leeg
	// zolang niemand het item gematcht heeft.
	ExternalIDs ExternalIDs

	// AppliedExternalIDs bewijst uitsluitend daadwerkelijk gepubliceerde metadata.
	AppliedExternalIDs ExternalIDs

	// EpisodeExternalIDs en AirDate zijn het eigen providernummer en de
	// uitzenddatum van een aflevering (migratie 0041). Alleen gevuld zolang de
	// toegepaste match van de serie en de nummers van het item dezelfde zijn als
	// toen ze werden opgehaald; anders leeg, en leeg is onbekend.
	EpisodeExternalIDs ExternalIDs
	AirDate            *string
	// EpisodeFactsBasis zegt waarop die twee berusten, en is leeg zonder een van
	// beide. Nu alleen EpisodeBasisPosition.
	EpisodeFactsBasis string

	// Facts zijn de providergegevens van de toegepaste match van een film of
	// serie (ProviderFacts); nil zolang die er niet zijn of de match intussen
	// een andere is.
	Facts *ProviderFacts

	// Afgeleid en niet opgeslagen. Ze staan hier omdat het wire-type ze draagt
	// en de leeslaag ze per pagina in één keer ophaalt.
	// Het aantal gekeken afleveringen staat hier niet: dat verschilt per
	// gebruiker en de catalogus kent geen aanvrager, zie WatchedEpisodeCounts.
	DurationMs   *int64
	ChildCount   *int
	EpisodeCount *int
	PosterID     *id.ID
	BackdropID   *id.ID
	LogoID       *id.ID
	Versions     []Version
}

// EpisodeBasisPosition: nummer en datum zijn afgeleid van de plek van de
// aflevering (seizoen en nummer op schijf) in de lijst van de provider. Niets
// van het bestand zelf is ermee vergeleken.
const EpisodeBasisPosition = "position"

// ExternalIDs zijn nummers bij externe catalogi, per provider. Nu alleen TMDB:
// dat is de enige bron die de server zelf vastlegt (metadata_candidates).
type ExternalIDs struct {
	TMDB *int
	// IMDB en TVDB zijn de nummers die TMDB bij de toegepaste match opgeeft
	// (ProviderFacts). Overgenomen, niet zelf bij die catalogi nagegaan, en
	// nooit zonder TMDB ernaast.
	IMDB *string
	TVDB *int
}

// IsZero zegt of er geen enkel nummer is.
func (e ExternalIDs) IsZero() bool { return e.TMDB == nil }

// Version is één versie van een item.
type Version struct {
	ID         id.ID
	ItemID     id.ID
	Container  string
	DurationMs int64
	Edition    string
	BitrateBps *int64
	FileCount  int
	// SizeBytes is de som van de aanwezige mediabestanden van de versie, dezelfde
	// bestanden die FileCount telt.
	SizeBytes int64
	Streams   []Stream
	// Internal source eligibility; never a wire field or an authorization rule.
	AuxiliaryOnly bool
}

// Stream is één spoor, ingebed of los.
type Stream struct {
	ID        id.ID
	VersionID id.ID
	FileID    id.ID
	Kind      string
	Index     *int
	Ordinal   int

	Codec     string
	Profile   string
	Width     *int
	Height    *int
	BitDepth  *int
	FrameRate *float64

	Channels      *int
	ChannelLayout string

	Language string
	Title    string

	IsDefault         bool
	IsForced          bool
	IsHearingImpaired bool
	IsExternal        bool

	SubtitleFormat string

	// ColorTransfer en DoviProfile zijn rauw zoals ffprobe ze gaf; de planner
	// (PS-6) leest er beleid uit.
	ColorTransfer string
	DoviProfile   *int
}

// ProbedVersion is wat de scanner na een geslaagde analyse wegschrijft.
type ProbedVersion struct {
	Container  string
	DurationMs int64
	BitrateBps int64
	Detection  ffprobe.DetectionMap
	Streams    []ffprobe.Stream
}
