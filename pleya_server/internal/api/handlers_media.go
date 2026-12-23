package api

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"strconv"

	"github.com/edde746/plezy/pleya_server/internal/transcode"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// artworkContentTypes zijn de drie die het contract noemt.
var artworkContentTypes = map[string]string{
	".jpg":  "image/jpeg",
	".jpeg": "image/jpeg",
	".png":  "image/png",
	".webp": "image/webp",
}

// handleArtwork levert een afbeelding die naast de media op schijf staat.
//
// De width-parameter wordt gelezen en levert het origineel. Dat is geen
// afwijking van het contract: de server levert "de dichtstbijzijnde beschikbare
// maat", en zolang er één maat is, is dat die. Afgeleide formaten renderen en
// cachen hoort bij PS-7, samen met de providers die de andere maten aanleveren.
func (s *Server) handleArtwork(w http.ResponseWriter, r *http.Request) {
	artworkID, ok := s.pathID(w, r, "artwork_id")
	if !ok {
		return
	}

	// Een pin heeft een eigen onveranderlijke identiteit, onafhankelijk van de
	// mutable provider-artworkrij. Eerst rechten, pas daarna eventuele bron-I/O.
	pin, pinLibrary, pinErr := s.opts.Catalog.ArtworkPin(r.Context(), artworkID)
	if pinErr == nil {
		if !s.authorizeLibrary(w, r, pinLibrary) {
			return
		}
		file, resolveErr := s.pins.Resolve(r.Context(), pin)
		s.artworkAuthenticated(func(w http.ResponseWriter, fresh *http.Request) {
			if !s.authorizeLibrary(w, fresh, pinLibrary) {
				return
			}
			_, currentLibrary, err := s.opts.Catalog.ArtworkPin(fresh.Context(), artworkID)
			if err != nil {
				s.writeStoreError(w, err)
				return
			}
			if currentLibrary != pinLibrary {
				writeError(w, s.log, CodeNotFound, "not found", nil)
				return
			}
			if resolveErr != nil {
				s.writeArtworkError(w, resolveErr)
				return
			}
			s.serveArtworkFile(w, fresh, file)
		}).ServeHTTP(w, r)
		return
	}
	if !errors.Is(pinErr, catalog.ErrNotFound) {
		s.writeStoreError(w, pinErr)
		return
	}
	file, libraryID, err := s.opts.Catalog.ArtworkFile(r.Context(), artworkID)
	if errors.Is(err, catalog.ErrNotFound) && s.opts.CacheDir != "" {
		// Geen afbeelding naast de media: misschien een die een provider in de
		// cache zette (0013). Dezelfde autorisatie en dezelfde validator.
		file, libraryID, err = s.opts.Catalog.ProviderArtworkFile(r.Context(), artworkID, s.opts.CacheDir)
	}
	if err != nil {
		// Een artwork-id dat de server niet heeft is een normale toestand en geen
		// storing: in v1 levert hij uitsluitend afbeeldingen die op schijf staan.
		s.writeStoreError(w, err)
		return
	}
	if !s.authorizeLibrary(w, r, libraryID) {
		return
	}

	s.serveArtworkFile(w, r, file)
}

func (s *Server) serveArtworkFile(w http.ResponseWriter, r *http.Request, file catalog.FileOnDisk) {
	// De validator hangt aan het id én aan generation. Het id alleen is niet
	// genoeg: een afbeelding die in plaats wordt vervangen houdt zijn
	// media_files-rij en dus zijn id, terwijl de bytes veranderen. generation
	// loopt bij zo'n vervanging wel op, want de scanner legt het bestand opnieuw
	// vast.
	//
	// Dit herstelt de belofte bij de ETag-header voor dit endpoint en zegt niets
	// over de validator voor mediabytes. Of generation dáár de juiste basis is,
	// is poort 4 uit docs/pleya-server-gates.md, en die staat open tot PS-4.
	// Een gevraagde breedte levert een trede van de ladder, of het origineel.
	// Elke trede heeft een eigen validator: dezelfde URL met een andere width
	// zijn andere bytes. Een ongeldige width wordt genegeerd en geeft het origineel.
	// De trede staat vast vóór de If-None-Match-controle; gemaakt wordt hij pas
	// als er bytes geleverd moeten worden.
	step := 0
	// Een titellogo heeft een doorzichtige achtergrond en een trede is altijd
	// JPEG: een logo gaat daarom nooit de ladder op.
	if width, err := strconv.Atoi(r.URL.Query().Get("width")); err == nil && width >= 1 && width <= 4096 && file.Kind != "logo" {
		step = s.opts.Artwork.Plan(file.Source, file.Kind, width)
	}
	etagFor := func(step int) string {
		source := file.ID.String() + ":" + strconv.FormatInt(file.Generation, 10)
		if step > 0 {
			source += ":w" + strconv.Itoa(step)
		}
		return `"` + shortHash(source) + `"`
	}
	etag := etagFor(step)
	w.Header().Set("ETag", etag)
	// Geen immutable: dezelfde URL kan andere bytes gaan leveren zodra de
	// afbeelding op schijf vervangen wordt. Cachen mag, blijven geloven zonder
	// te vragen niet. Een revalidatie die niets oplevert is een 304 en kost
	// vrijwel niets; een poster die een jaar verkeerd blijft staan wel.
	w.Header().Set("Cache-Control", "public, max-age=300, must-revalidate")

	if match := r.Header.Get("If-None-Match"); match != "" && strings.Contains(match, etag) {
		w.WriteHeader(http.StatusNotModified)
		return
	}

	served := file
	if step > 0 {
		key := file.ID.String() + "_" + strconv.FormatInt(file.Generation, 10)
		if opened, err := s.opts.Artwork.Open(r.Context(), file.Source, key, step); err == nil {
			defer opened.Close()
			s.serveOpenFile(w, r, opened, file, "image/jpeg")
			return
		} else {
			// Terugval op het origineel, met de validator van het origineel: een
			// cache mag de originele bytes niet onder de validator van een trede bewaren.
			w.Header().Set("ETag", etagFor(0))
		}
	}
	contentType, known := artworkContentTypes[strings.ToLower(filepath.Ext(served.Source.Path()))]
	if !known {
		contentType = "application/octet-stream"
	}
	s.serveFile(w, r, served, contentType)
}

// subtitleRetryAfterSeconds is what a client waits before it asks for a track that is not ready.
const subtitleRetryAfterSeconds = "5"

// subtitleContentTypes volgen hoofdstuk 12 van de specificatie.
var subtitleContentTypes = map[string]string{
	"srt": "application/x-subrip",
	"ass": "text/x-ssa",
	"ssa": "text/x-ssa",
	"vtt": "text/vtt",
}

// handleSubtitle levert een los ondertitelbestand.
//
// Klasse authenticated, of met een streamtoken in de querystring. Draagt de
// aanvraag een streamtoken, dan opent dat precies één mediaresource: het spoor
// moet bij de versie horen waar het token voor is uitgegeven.
func (s *Server) handleSubtitle(w http.ResponseWriter, r *http.Request, versionScope *id.ID) {
	streamID, err := id.Parse(r.PathValue("subtitle_id"))
	if err != nil {
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	}

	file, versionID, libraryID, err := s.opts.Catalog.SubtitleFile(r.Context(), streamID)
	embedded, index := false, 0
	if errors.Is(err, catalog.ErrNotFound) && s.transcodeEnabled() {
		file, versionID, libraryID, index, err = s.opts.Catalog.EmbeddedSubtitleFile(r.Context(), streamID)
		embedded = err == nil
	}
	if err != nil {
		s.writeStoreError(w, err)
		return
	}

	if !s.canReadSubtitle(w, r, versionScope, versionID, libraryID) {
		return
	}
	if embedded {
		user, ok := streamRequester(r)
		if !ok {
			writeError(w, s.log, CodeTokenInvalid, "token invalid", nil)
			return
		}
		path, extractErr := s.opts.Transcode.ExtractSubtitle(r.Context(), transcode.SubtitleParams{
			User: user, Input: file.Source, StreamIndex: index, Format: file.Format, Generation: file.Generation,
		})
		if extractErr != nil {
			s.writeSubtitlePreparationError(w, r, streamID, extractErr)
			return
		}
		file.Source = mediafile.Local(path)
	}

	contentType, known := subtitleContentTypes[file.Format]
	if !known {
		contentType = "text/plain; charset=utf-8"
	}
	if embedded {
		if file.Format == "pgs" || file.Format == "dvdsub" {
			contentType = "application/x-matroska"
		}
		// Preparation may outlive a token or permission; re-authorize before delivery.
		s.streamAuthorized(func(w http.ResponseWriter, fresh *http.Request, scope *id.ID) {
			if s.canReadSubtitle(w, fresh, scope, versionID, libraryID) {
				s.serveFile(w, fresh, file, contentType)
			}
		}).ServeHTTP(w, r)
		return
	}
	s.serveFile(w, r, file, contentType)
}

// writeSubtitlePreparationError answers a preparation that is not finished. Busy means the
// extraction runs on: the client repeats after Retry-After and joins it. A server going down
// is no failure of this track, so the repeat is also the right answer there.
func (s *Server) writeSubtitlePreparationError(w http.ResponseWriter, r *http.Request, streamID id.ID, err error) {
	if errors.Is(err, transcode.ErrBusy) || errors.Is(err, transcode.ErrStopped) {
		w.Header().Set("Retry-After", subtitleRetryAfterSeconds)
		writeError(w, s.log, CodeTranscodeBusy, "the subtitle is still being prepared", nil)
		return
	}
	if r.Context().Err() == nil {
		s.log.Warn("subtitle extraction failed", "stream", streamID.String(), "error", err.Error())
	}
	writeError(w, s.log, CodeTranscodeFailed, "the subtitle could not be prepared", nil)
}

func (s *Server) canReadSubtitle(w http.ResponseWriter, r *http.Request, versionScope *id.ID, versionID, libraryID id.ID) bool {
	if versionScope != nil {
		if *versionScope != versionID {
			writeError(w, s.log, CodeNotFound, "not found", nil)
			return false
		}
		return true
	}
	return s.authorizeLibrary(w, r, libraryID)
}

// serveFile levert de bytes van één bestand van de read-only mount.
func (s *Server) serveFile(w http.ResponseWriter, r *http.Request, file catalog.FileOnDisk, contentType string) {
	f, _, ok := s.openMedia(w, file.Source)
	if !ok {
		return
	}
	defer f.Close()
	s.serveOpenFile(w, r, f, file, contentType)
}

// openMedia opent een bestand voor levering, of schrijft de foutrespons.
//
// Een bestand dat de catalogus kent en de schijf niet, is een opslag die niet
// levert en geen resource die niet bestaat. Een bestand dat buiten de
// bibliotheek uitkomt of geen gewoon bestand is krijgt hetzelfde antwoord: de
// client kan er niets anders mee, en waar de koppeling heen wijst gaat hem niets
// aan. Een leesfout van de schijf blijft een interne fout, zoals het was.
func (s *Server) openMedia(w http.ResponseWriter, src mediafile.Source) (*os.File, os.FileInfo, bool) {
	f, err := src.Open()
	if err != nil {
		refused := mediafile.Refused(err)
		if refused {
			s.log.Warn("mediabestand geweigerd", "root", src.Root, "error", err.Error())
		}
		if refused || errors.Is(err, os.ErrNotExist) {
			writeError(w, s.log, CodeVersionUnavailable, "file is not readable right now", nil)
			return nil, nil, false
		}
		writeInternal(w, s.log, err)
		return nil, nil, false
	}
	info, err := f.Stat()
	if err != nil {
		f.Close()
		writeInternal(w, s.log, err)
		return nil, nil, false
	}
	return f, info, true
}

// De descriptor is al onder de artwork-purgegrens geopend; trage HTTP-I/O
// mag de purge niet blokkeren. copyRange behoudt zijn intrekkingscontrole.
func (s *Server) serveOpenFile(w http.ResponseWriter, r *http.Request, f *os.File, file catalog.FileOnDisk, contentType string) {
	info, err := f.Stat()
	if err != nil {
		writeInternal(w, s.log, err)
		return
	}

	w.Header().Set("Content-Type", contentType)
	w.Header().Set("Content-Length", fmt.Sprintf("%d", info.Size()))

	if r.Method == http.MethodHead {
		w.WriteHeader(http.StatusOK)
		return
	}
	s.copyRange(w, r, f, 0, info.Size(), file.Source.Path())
}

func shortHash(v string) string {
	sum := sha256.Sum256([]byte(v))
	return hex.EncodeToString(sum[:16])
}
