package api

import (
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"path/filepath"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/audit"
	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/config"
	"github.com/edde746/plezy/pleya_server/internal/mediafile"
)

// CRUD op /libraries (S2.2, J.3 venster 2). Klasse admin, zoals elk
// beheeroppervlak: requireAdmin schrijft de 404 die een niet-beheerder hoort te
// zien, byte-gelijk aan die van een gebruiker die niet meer bestaat.
//
// De handlers lezen geen media. CreateLibrary en UpdateLibrary in
// internal/catalog blijven ongewijzigd sinds S2.2: zij toetsen alleen
// structureel (geen overlap met een bestaande root of met een andere root in
// dezelfde aanvraag). Sinds S2.3 toetst rootProblem hieronder elk root_path
// eerst als tekst tegen s.opts.MediaRoots. Alleen een pad dat daar doorkomt
// wordt op schijf geopend, om een koppeling uit de mount te weigeren; op een pad
// daarbuiten komt er geen stat-aanroep (K rij 10).

func validLibraryKind(kind string) bool {
	for _, k := range config.LibraryKinds {
		if k == kind {
			return true
		}
	}
	return false
}

// rootOffered zegt of root onder één van s.opts.MediaRoots valt, de door de
// operator gedeclareerde mounts (S2.3, `PLEYA_SERVER_MEDIA_DIRS`).
//
// De echte NAS-installatie hangt meerdere bibliotheken onder één mount
// (`/media/library/Films`, `/media/library/Series`, zie
// testsupport/fixtures/nas-schema7.sql), dus dit is een prefixcontrole en geen
// gelijkheid: een offered root dekt zichzelf en elke submap eronder.
//
// Geen normalisatie: `filepath.Clean(root) != root` verwerpt in één klap een
// `../`, een dubbele slash en een spatie-genormaliseerde variant. Een pad dat
// tekstueel buiten de lijst valt wordt nooit op schijf opgezocht. Een pad dat
// erbinnen valt wel, en een koppeling die de mount verlaat wordt dan geweigerd.
func (s *Server) rootOffered(root string) bool { return s.rootProblem(root) == "" }

// Oorzaken in details.reason van storage.root_not_offered. De code blijft
// dezelfde (het contract is bevroren); een client kiest zijn zin op de reden.
const (
	rootReasonInvalidPath   = "invalid_path"
	rootReasonOutsideMounts = "outside_mounts"
	rootReasonNoRoots       = "no_roots"
	rootReasonInvalidField  = "invalid_field"
)

// rootProblem geeft de reden waarom root niet bruikbaar is, of "" als hij onder
// een aangeboden mount valt.
func (s *Server) rootProblem(root string) string {
	if root == "" || strings.ContainsRune(root, 0) || !filepath.IsAbs(root) || filepath.Clean(root) != root {
		return rootReasonInvalidPath
	}
	for _, offered := range s.opts.MediaRoots {
		if root == offered || strings.HasPrefix(root, strings.TrimSuffix(offered, "/")+"/") {
			// Een koppeling onder de mount die eruit wijst levert toch niets op; de
			// beheerder hoort dat hier. Dat hij nu niet te lezen is, telt niet.
			opened, err := mediafile.Source{Mounts: s.opts.MediaRoots, Root: root}.OpenRoot()
			if errors.Is(err, mediafile.ErrOutside) {
				return rootReasonOutsideMounts
			}
			if err == nil {
				opened.Close()
			}
			return ""
		}
	}
	return rootReasonOutsideMounts
}

// refuseRoot zegt waarom een pad niet kan, met het pad en bij een pad buiten de
// mounts ook de mounts die wel kunnen.
func (s *Server) refuseRoot(w http.ResponseWriter, root, reason string) {
	details := map[string]any{"reason": reason, "root": root}
	if reason == rootReasonOutsideMounts {
		details["mounts"] = append([]string{}, s.opts.MediaRoots...)
	}
	writeError(w, s.log, CodeStorageRootNotOffered, "root_paths: "+reason, details)
}

// refuseField meldt een onbruikbare titel, soort of scaninterval.
func refuseField(w http.ResponseWriter, log *slog.Logger, field, message string) {
	writeError(w, log, CodeStorageRootNotOffered, message,
		map[string]any{"reason": rootReasonInvalidField, "field": field})
}

// refuseConflict vertaalt een botsing uit de store naar een weigering met de
// oorzaak. Zonder RootConflict (de sentinel alleen) blijft het de oude, kale tekst.
func (s *Server) refuseConflict(w http.ResponseWriter, err error) {
	var conflict *catalog.RootConflict
	if !errors.As(err, &conflict) {
		writeError(w, s.log, CodeStorageRootNotOffered, "root not offered", nil)
		return
	}
	details := map[string]any{"reason": conflict.Reason, "root": conflict.Root, "with": conflict.With}
	if conflict.Library != "" {
		details["library"] = conflict.Library
	}
	writeError(w, s.log, CodeStorageRootNotOffered, "root_paths: "+conflict.Reason, details)
}

func (s *Server) handleCreateLibrary(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}

	var req CreateLibraryRequest
	if !s.decodeBody(w, r, &req, CodeStorageRootNotOffered) {
		return
	}

	req.Title = strings.TrimSpace(req.Title)
	if req.Title == "" {
		refuseField(w, s.log, "title", "title must not be blank")
		return
	}
	if !validLibraryKind(req.Kind) {
		refuseField(w, s.log, "kind", "unknown kind")
		return
	}
	if len(req.RootPaths) == 0 {
		writeError(w, s.log, CodeStorageRootNotOffered, "root_paths must not be empty",
			map[string]any{"reason": rootReasonNoRoots})
		return
	}
	for _, root := range req.RootPaths {
		if reason := s.rootProblem(root); reason != "" {
			s.refuseRoot(w, root, reason)
			return
		}
	}
	if req.ScanIntervalSeconds != nil && *req.ScanIntervalSeconds <= 0 {
		refuseField(w, s.log, "scan_interval_seconds", "scan_interval_seconds must be positive")
		return
	}

	scanOnStart := true
	if req.ScanOnStart != nil {
		scanOnStart = *req.ScanOnStart
	}

	lib, err := s.opts.Catalog.CreateLibrary(r.Context(), req.Title, req.Kind, req.RootPaths)
	switch {
	case errors.Is(err, catalog.ErrSlugTaken):
		writeError(w, s.log, CodeSlugTaken, "slug taken", nil)
		return
	case errors.Is(err, catalog.ErrRootNotOffered):
		s.refuseConflict(w, err)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}

	// scan_interval_seconds en scan_on_start zijn geen kolommen die
	// CreateLibrary zet (die blijven op hun default totdat een beheerder ze
	// expliciet kiest); een POST met een van beide erbij is een PATCH in
	// dezelfde aanvraag en geen tweede aanmaakpad in de store.
	if req.ScanIntervalSeconds != nil || req.ScanOnStart != nil {
		lib, err = s.opts.Catalog.UpdateLibrary(r.Context(), lib.ID, catalog.LibraryUpdate{
			ScanIntervalSet:     req.ScanIntervalSeconds != nil,
			ScanIntervalSeconds: req.ScanIntervalSeconds,
			ScanOnStart:         &scanOnStart,
		})
		if err != nil {
			writeInternal(w, s.log, err)
			return
		}
	}

	s.auditEvent(r, auditCreateLibrary, lib.ID.String(), audit.OutcomeOK,
		map[string]any{"title": lib.Title, "kind": lib.Kind})
	writeJSON(w, http.StatusCreated, s.adminLibraryWire(lib))
}

func (s *Server) handleUpdateLibrary(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}
	libraryID, ok := s.pathID(w, r, "library_id")
	if !ok {
		return
	}

	// Nodig vóór de body zelfs gelezen is: de not-empty-check hieronder moet
	// de nieuwe kind tegen de huidige vergelijken (niet tegen "is er een kind
	// meegestuurd"), en zonder deze aanroep zou een niet-bestaand id pas na de
	// mutatiepoging in de store aan het licht komen.
	current, err := s.opts.Catalog.Library(r.Context(), libraryID)
	if err != nil {
		s.writeStoreError(w, err)
		return
	}
	if current.Managed == catalog.ManagedConfig {
		writeError(w, s.log, CodeLibraryConfigManaged, "config-managed library cannot be changed", nil)
		return
	}

	var req UpdateLibraryRequest
	if !s.decodeBody(w, r, &req, CodeStorageRootNotOffered) {
		return
	}

	patch := catalog.LibraryUpdate{ScanOnStart: req.ScanOnStart}

	if req.Title != nil {
		var title *string
		if err := json.Unmarshal(req.Title, &title); err != nil {
			refuseField(w, s.log, "title", "title unreadable")
			return
		}
		if title == nil {
			refuseField(w, s.log, "title", "title must not be null")
			return
		}
		trimmed := strings.TrimSpace(*title)
		if trimmed == "" {
			refuseField(w, s.log, "title", "title must not be blank")
			return
		}
		patch.Title = &trimmed
	}
	if req.Kind != nil {
		var kind *string
		if err := json.Unmarshal(req.Kind, &kind); err != nil {
			refuseField(w, s.log, "kind", "kind unreadable")
			return
		}
		if kind == nil {
			refuseField(w, s.log, "kind", "kind must not be null")
			return
		}
		if !validLibraryKind(*kind) {
			refuseField(w, s.log, "kind", "unknown kind")
			return
		}
		patch.Kind = kind
	}
	if req.RootPaths != nil {
		if len(*req.RootPaths) == 0 {
			writeError(w, s.log, CodeStorageRootNotOffered, "root_paths must not be empty",
				map[string]any{"reason": rootReasonNoRoots})
			return
		}
		for _, root := range *req.RootPaths {
			if reason := s.rootProblem(root); reason != "" {
				s.refuseRoot(w, root, reason)
				return
			}
		}
		patch.RootPaths = *req.RootPaths
	}
	if req.ScanIntervalSeconds != nil {
		var seconds *int
		if err := json.Unmarshal(req.ScanIntervalSeconds, &seconds); err != nil {
			refuseField(w, s.log, "scan_interval_seconds", "scan_interval_seconds unreadable")
			return
		}
		if seconds != nil && *seconds <= 0 {
			refuseField(w, s.log, "scan_interval_seconds", "scan_interval_seconds must be positive")
			return
		}
		patch.ScanIntervalSet = true
		patch.ScanIntervalSeconds = seconds
	}

	// Alleen een écht andere kind vraagt om de not-empty-check. Zonder de
	// vergelijking met current.Kind zou een PATCH die de huidige kind gewoon
	// herhaalt (title-only clients sturen kind vaak toch mee) een gevulde
	// bibliotheek onnodig afwijzen.
	if patch.Kind != nil && *patch.Kind != current.Kind {
		empty, err := s.opts.Catalog.LibraryIsEmpty(r.Context(), libraryID)
		if err != nil {
			s.writeStoreError(w, err)
			return
		}
		if !empty {
			writeError(w, s.log, CodeLibraryNotEmpty, "library is not empty", nil)
			return
		}
	}

	lib, err := s.opts.Catalog.UpdateLibrary(r.Context(), libraryID, patch)
	switch {
	case errors.Is(err, catalog.ErrNotFound):
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	case errors.Is(err, catalog.ErrRootNotOffered):
		s.refuseConflict(w, err)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}

	s.auditEvent(r, auditUpdateLibrary, lib.ID.String(), audit.OutcomeOK, nil)
	writeJSON(w, http.StatusOK, s.adminLibraryWire(lib))
}

func (s *Server) handleDeleteLibrary(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}
	libraryID, ok := s.pathID(w, r, "library_id")
	if !ok {
		return
	}

	lib, err := s.opts.Catalog.Library(r.Context(), libraryID)
	if err != nil {
		s.writeStoreError(w, err)
		return
	}
	if lib.Managed == catalog.ManagedConfig {
		writeError(w, s.log, CodeLibraryConfigManaged, "config-managed library cannot be changed", nil)
		return
	}

	var req DeleteLibraryRequest
	if !s.decodeBody(w, r, &req, CodeLibraryConfirmMismatch) {
		return
	}
	if req.Confirm != lib.Title {
		s.auditEvent(r, auditDeleteLibrary, lib.ID.String(), audit.OutcomeDenied,
			map[string]any{"reason": "confirm_mismatch"})
		writeError(w, s.log, CodeLibraryConfirmMismatch,
			"confirm must be the library title", map[string]any{"expected": lib.Title})
		return
	}

	if err := s.opts.Catalog.DeleteLibrary(r.Context(), libraryID); err != nil {
		if errors.Is(err, catalog.ErrNotFound) {
			writeError(w, s.log, CodeNotFound, "not found", nil)
			return
		}
		writeInternal(w, s.log, err)
		return
	}

	s.auditEvent(r, auditDeleteLibrary, libraryID.String(), audit.OutcomeOK,
		map[string]any{"title": lib.Title})
	w.WriteHeader(http.StatusNoContent)
}

// handleAdoptLibrary neemt een bibliotheek uit PLEYA_SERVER_LIBRARIES over in
// de database (S2.5, J.3 rij 6, PS-11A criterium 7). Zelfde id en slug; daarna
// negeert de server de .env-regel voor die bibliotheek en meldt dat bij het
// opstarten. Geen body, en niets aan het bestandssysteem.
func (s *Server) handleAdoptLibrary(w http.ResponseWriter, r *http.Request) {
	if _, ok := s.requireAdmin(w, r); !ok {
		return
	}
	libraryID, ok := s.pathID(w, r, "library_id")
	if !ok {
		return
	}

	lib, err := s.opts.Catalog.AdoptLibrary(r.Context(), libraryID)
	switch {
	case errors.Is(err, catalog.ErrNotFound):
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return
	case errors.Is(err, catalog.ErrNotConfigManaged):
		// Een geweigerde beheerhandeling krijgt een regel, net als een DELETE
		// met de verkeerde bevestiging: wie het log leest, ziet ook de poging
		// die niets veranderde.
		s.auditEvent(r, auditAdoptLibrary, libraryID.String(), audit.OutcomeDenied,
			map[string]any{"reason": "not_config_managed"})
		writeError(w, s.log, CodeLibraryNotConfigManaged, "library is not config-managed", nil)
		return
	case err != nil:
		writeInternal(w, s.log, err)
		return
	}

	s.auditEvent(r, auditAdoptLibrary, lib.ID.String(), audit.OutcomeOK,
		map[string]any{"title": lib.Title, "slug": lib.Slug})
	writeJSON(w, http.StatusOK, s.adminLibraryWire(lib))
}

// adminLibraryWire is Library met de velden die alleen klasse admin ziet
// (J.3): de aanroeper heeft requireAdmin al gehaald, dus dit is de volledige
// vorm en niet een keuze die de handler nog moet maken.
func (s *Server) adminLibraryWire(l catalog.Library) Library {
	managed := string(l.Managed)
	scanInterval := l.ScanIntervalSeconds
	wire := Library{
		ID:                  l.ID.String(),
		Title:               l.Title,
		Kind:                l.Kind,
		ItemCount:           l.ItemCount,
		Managed:             &managed,
		ScanIntervalSeconds: &scanInterval,
		ScanOnStart:         &l.ScanOnStart,
	}
	if s.opts.NextScanAt != nil {
		var next *string
		if at, ok := s.opts.NextScanAt(l.ID); ok {
			formatted := formatTime(at.UTC())
			next = &formatted
		}
		wire.NextScanAt = &next
	}
	return wire
}
