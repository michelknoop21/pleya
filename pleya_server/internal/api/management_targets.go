package api

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"strings"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/operations"
)

// Elk voorstel noemt zijn doel. Voor de meeste capabilities is de padparameter
// zelf een resource. Bij drie wijst hij een regel aan (een geschiedenisregel,
// een download, een omzetsessie); die zoekt lookupTarget op. En wat een body aan
// id's draagt (bibliotheken bij rechten, titels bij een lijst) krijgt een naam
// via nameBodyResources. Wie een naam te zien krijgt, beslist alleen
// renderOperationFor met resourceReadable.

// lookupRoutes zijn de capabilities waarvan de padparameter een regel aanwijst.
var lookupRoutes = map[string]string{
	"deleteHistoryEntry":   "history_id",
	"deleteDownload":       "download_id",
	"stopTranscodeSession": "session_id",
}

func hasLookup(c capability) bool { return lookupRoutes[c.name] != "" }

// target is waar een opgezochte regel over gaat. changes zegt welke regel het
// is, want van één titel kunnen er meer bestaan.
type target struct {
	found          bool
	itemID, userID string
	changes        []PreviewChangeWire
}

// lookupTarget zoekt de regel op met de rechten van de voorbereider: een eigen
// geschiedenisregel of download, of een omzetsessie. Bestaat hij niet, dan
// blijft het doel leeg en legt de revisie dat vast.
func (s *Server) lookupTarget(ctx context.Context, a actor, c capability, p opParams) (target, error) {
	param := lookupRoutes[c.name]
	if param == "" {
		return target{}, nil
	}
	rowID, err := id.Parse(p.Path[param])
	if err != nil {
		return target{}, nil
	}
	detail := map[string]string{}
	out := target{found: true}
	if c.name == "stopTranscodeSession" {
		if s.opts.Transcode == nil {
			return target{}, nil
		}
		sess, ok := s.opts.Transcode.Get(rowID)
		if !ok {
			return target{}, nil
		}
		item, err := s.resources(ctx).VersionItem(ctx, sess.VersionID)
		if err != nil && !errors.Is(err, operations.ErrNotFound) {
			return target{}, err
		}
		if err == nil {
			out.itemID = item.String()
		}
		out.userID = sess.UserID.String()
		detail["started_at"] = formatTime(sess.StartedAt)
	} else {
		read := s.resources(ctx).HistoryEntry
		if c.name == "deleteDownload" {
			read = s.resources(ctx).Download
		}
		row, err := read(ctx, a.userID, rowID)
		if errors.Is(err, operations.ErrNotFound) {
			return target{}, nil
		}
		if err != nil {
			return target{}, err
		}
		out.itemID = row.ItemID.String()
		if row.DeviceName != "" && row.DeviceName != unknownDeviceName {
			detail["device_name"] = row.DeviceName
		}
		if c.name == "deleteDownload" {
			detail["created_at"] = formatTime(row.At)
		} else {
			detail["ended_at"] = formatTime(row.At)
		}
	}
	from, err := json.Marshal(detail)
	if err != nil {
		return target{}, err
	}
	out.changes = []PreviewChangeWire{{Field: param, From: from, To: json.RawMessage("null")}}
	return out, nil
}

// preparerReachesLookup is R3 voor een opgezochte regel, met de fout van de
// gewone route: een geschiedenisregel of download van een ander is dezelfde 404
// als een onbekende (DeleteHistoryEntry, ownDownload). Een omzetsessie toetst
// hij alleen voor wie beheert; elke andere aanvrager gaat door naar mayPrepare,
// dat hem weigert zonder iets over de sessie te zeggen.
func (s *Server) preparerReachesLookup(w http.ResponseWriter, r *http.Request, a actor, c capability, p opParams) bool {
	if c.classes[0].needsAdmin() && !a.canAdminister() {
		return true
	}
	found, err := s.lookupTarget(r.Context(), a, c, p)
	if err != nil {
		writeInternal(w, s.log, err)
		return false
	}
	if !found.found {
		writeError(w, s.log, CodeNotFound, "not found", nil)
		return false
	}
	return true
}

// maxNamedBodyResources begrenst hoeveel id's uit een body een naam krijgen. Een
// lijst mag 5000 titels dragen; wat erboven zit staat met zijn id in changes.
const maxNamedBodyResources = 500

// nameBodyResources voegt aan de preview een resource toe voor elk id in de body
// (en in de huidige waarde) dat een bibliotheek, item of gebruiker aanwijst. De
// revisie bindt deze namen niet: de id's staan in params_hash, en een naam die
// verandert wijst nog steeds hetzelfde aan. Zo zegt de revisie ook niets over
// een id dat de voorbereider niet mag lezen.
func (s *Server) nameBodyResources(ctx context.Context, c capability, p opParams, preview *OperationPreviewWire) error {
	seen := map[string]bool{}
	for _, res := range preview.Resources {
		seen[res.Kind+" "+res.ID] = true
	}
	left := maxNamedBodyResources
	for _, ref := range c.named {
		var ids []id.ID
		add := func(raw string) {
			parsed, err := id.Parse(raw)
			if err != nil || left == 0 || seen[string(ref.kind)+" "+parsed.String()] {
				return
			}
			seen[string(ref.kind)+" "+parsed.String()] = true
			ids = append(ids, parsed)
			left--
		}
		field, nested, _ := strings.Cut(ref.path, ".")
		if raw, ok := p.bodyField(field); ok {
			idsIn(raw, nested, add)
		}
		for _, change := range preview.Changes {
			if change.Field == field {
				idsIn(change.From, nested, add)
			}
		}
		if len(ids) == 0 {
			continue
		}
		labels, err := s.opts.Operations.Labels(ctx, string(ref.kind), ids)
		if err != nil {
			return err
		}
		for _, one := range ids {
			label, ok := labels[one]
			if !ok || label == "" {
				label = one.String()
			}
			preview.Resources = append(preview.Resources, PreviewResourceWire{Kind: string(ref.kind), ID: one.String(), Label: label})
		}
	}
	preview.Summary = summaryFor(c, preview.Resources)
	return nil
}

// idsIn geeft elk id in raw door: een tekst, een lijst teksten, of het veld
// nested van elk object in een lijst.
func idsIn(raw json.RawMessage, nested string, add func(string)) {
	var one string
	if json.Unmarshal(raw, &one) == nil {
		add(one)
		return
	}
	var list []json.RawMessage
	if json.Unmarshal(raw, &list) != nil {
		return
	}
	for _, entry := range list {
		if nested != "" {
			var object map[string]json.RawMessage
			if json.Unmarshal(entry, &object) != nil {
				continue
			}
			entry = object[nested]
		}
		var value string
		if json.Unmarshal(entry, &value) == nil {
			add(value)
		}
	}
}

// readCache bewaart binnen één weergave wat resourceReadable al opzocht, zodat
// een lijst met honderden titels geen honderden queries kost. De regel zelf
// blijft in resourceReadable; dit onthoudt alleen de antwoorden.
type readCache struct {
	items  map[id.ID]id.ID
	access map[[2]id.ID]bool
}

type readCacheKey struct{}

func (s *Server) withReadCache(ctx context.Context, resources []PreviewResourceWire) (context.Context, error) {
	cache := &readCache{items: map[id.ID]id.ID{}, access: map[[2]id.ID]bool{}}
	var ids []id.ID
	for _, res := range resources {
		if resourceKind(res.Kind) != resItem {
			continue
		}
		if parsed, err := id.Parse(res.ID); err == nil {
			ids = append(ids, parsed)
		}
	}
	if len(ids) > 0 && s.opts.Operations != nil {
		items, err := s.opts.Operations.ItemLibraries(ctx, ids)
		if err != nil {
			return ctx, err
		}
		cache.items = items
	}
	return context.WithValue(ctx, readCacheKey{}, cache), nil
}

// itemLibrary geeft de bibliotheek van een item, of catalog.ErrNotFound.
func (s *Server) itemLibrary(ctx context.Context, itemID id.ID) (id.ID, error) {
	if cache, ok := ctx.Value(readCacheKey{}).(*readCache); ok {
		if library, ok := cache.items[itemID]; ok {
			return library, nil
		}
		return id.Nil, catalog.ErrNotFound
	}
	item, err := s.opts.Catalog.Item(ctx, itemID)
	if err != nil {
		return id.Nil, err
	}
	return item.LibraryID, nil
}
