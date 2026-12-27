package api_test

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// De samenvattende ronde over de autorisatiematrix (S1.7, K rij 2 en K.3).
//
// Dit bestand is de uitbreiding van authorize_test.go die DEC-126 vraagt; het
// staat er los van omdat dat bestand al bijna negenhonderd regels telt en één
// bestand één verantwoordelijkheid houdt. authorize_test.go bewijst de
// matrixregels 1 tot en met 13 op de bibliotheekketen, elk met zijn eigen
// opstelling; hier staan de regels die S1 heeft toegevoegd, tabelgedreven.
//
// # De vorm van de tabel, en waarom hij niet drie kolommen heeft
//
// K rij 2 beschrijft de ronde als "owner 2xx, member 404, restricted 404". Op
// vier van de twaalf nieuwe regels past dat niet. Regel 17 (GET /server) en
// regel 22 (GET /users/me) geven élke rol 200. Regel 24 en 25 (de API-tokens)
// zijn klasse authenticated op jezelf en een beheerhandeling met `user_id` van
// een ander. Regel 27 (login en refresh in cookiemodus) is klasse public en
// gaat over herkomst, niet over rol. Een tabel met drie vaste kolommen zou die
// vier als uitzondering moeten wegschrijven, en een tabel die voor een derde
// uit uitzonderingen bestaat meet niets meer.
//
// De vorm hieronder maakt daarom twee wijzigingen aan de beschrijving, en drie
// van de vier gevallen verdwijnen erdoor.
//
//  1. **De eenheid is een probe en niet een endpoint.** Regel 24 en 25 zijn elk
//     twee probes: dezelfde route zonder `user_id` (over jezelf) en met
//     `user_id` van een ander (over een ander). Zo geformuleerd hebben ze
//     precies de gewone vorm, en dat is ook wat de matrix zelf zegt: het is
//     dezelfde vorm als regel 15, GET /sessions.
//  2. **De cel is een uitkomst uit een gesloten paar, niet een status.** Elke
//     probe levert per actor óf het eigen antwoord van het endpoint (`answers`,
//     met de status die daarbij hoort) óf de canonieke weigering van deze as
//     (`refused`). Regel 17 en 22 zijn dan `answers` voor alle vier de rollen,
//     en dat is geen lege cel: een implementatie die requireAdmin per ongeluk
//     op GET /users/me zet blijft groen op elke andere controle en breekt
//     alleen voor de twee rollen die niemand met de hand probeert. De matrix
//     zegt dat er zelf bij.
//
// Het vierde geval, regel 27, blijft over en wordt geen uitzondering maar een
// tweede as. De rollentabel meet identiteit; regel 27 heeft geen identiteit,
// want het endpoint bestaat juist om er een te maken. Wat er wél op past is de
// herkomst, en die heeft dezelfde tweedeling: toegelaten, of de canonieke
// weigering van díé as (403 `auth.origin_rejected`). Zelfde tabeltype, zelfde
// discipline, andere actorenlijst.
//
// # Wat "byte-gelijk" hier betekent, en tegen welke referentie
//
// De belofte stond na S1.5 op vijf plekken, elk met een eigen referentie: vier
// bestanden vergeleken met de weigering van `PATCH /users/{bestaande ander}`
// door een lid, terwijl K rij 2 letterlijk "een niet-bestaand id" noemt. Die
// twee zijn niet vanzelf hetzelfde, en twee plekken die hetzelfde beweren en
// uit elkaar lopen zijn erger dan één.
//
// De referentie is hier de sterkste van de twee, en het is er één:
// **`PATCH /users/{id}` op een id dat niet bestaat, gedaan door de owner.** Dat
// is wat deze server zegt over iets dat er werkelijk niet is, gezegd door
// iemand die het wél had mogen zien. Elke weigering in de tabel moet daar
// byte-gelijk aan zijn. canonicalNotFound hieronder legt daarnaast vast dat de
// oude referentie er zelf ook gelijk aan is, zodat de vijf verspreide claims
// vervangen worden en niet naast deze komen te staan.
//
// # Vier rollen en niet drie
//
// K rij 2 noemt owner, member en restricted. `admin` staat er hier bij omdat de
// adminklasse uit twee rollen bestaat: zonder die kolom is "een beheerder komt
// erbij" onbewezen, en een implementatie die alleen de owner doorlaat zou
// groen blijven.

// outcome is wat een probe met een bepaalde actor hoort op te leveren.
type outcome int

const (
	// answers: het endpoint geeft zijn eigen antwoord, met de status uit ok.
	answers outcome = iota
	// refused: de canonieke weigering van deze as, byte-gelijk.
	refused
	// notPermitted: de bibliotheek is zichtbaar maar het downloadrecht ontbreekt
	// (S23): 403 met library.download_not_permitted, geen 404.
	notPermitted
	memoryDenied
	// deleteNotPermitted: de bibliotheek is zichtbaar maar het recht manage
	// ontbreekt (DEC-212): 403 met library.delete_not_permitted, geen 404.
	deleteNotPermitted
)

func (o outcome) String() string {
	switch o {
	case answers:
		return "answers"
	case notPermitted:
		return "notPermitted"
	case deleteNotPermitted:
		return "deleteNotPermitted"
	}
	return "refused"
}

// matrixProbe is één rij van de ronde: een aanvraag, en per actor de uitkomst.
type matrixProbe struct {
	row    int    // regel in de autorisatiematrix, hoofdstuk 16.4
	name   string // wat er getoetst wordt, voor de subtestnaam
	method string
	path   func(f *matrixFixture) string
	body   func(f *matrixFixture) any
	ok     int // de status die answers betekent voor deze probe
	// missing, indien gezet, is dezelfde aanvraag op een resource die niet
	// bestaat. De weigering moet daar byte-gelijk aan zijn in plaats van aan de
	// referentie voor beheerhandelingen: een sessie van een ander is net zo
	// onvindbaar als een sessie die er niet is.
	missing func(f *matrixFixture) string
	expect  map[string]outcome
}

// matrixFixture is de opstelling waar elke probe uit put.
type matrixFixture struct {
	tokens    map[string]string
	self      map[string]id.ID
	other     id.ID  // het doel van een beheerhandeling: een bestaande gebruiker
	libraryID string // een bestaande bibliotheek, voor de PATCH/DELETE-probes van S2.2
	itemID    string // een bestaande film, voor de correcties op de metadata (41 tot en met 44)

	// S18: een lopende omzetsessie van de owner, voor regel 47 tot en met 49.
	playbackSessionID string
	// freshSession start een nieuwe omzetsessie van de owner en geeft zijn id,
	// voor de beheerprobes (regel 51) die de sessie stoppen.
	freshSession func() string

	// S23: een klaargezette download van de owner (regel 63 en 64) en een
	// functie die er een nieuwe aanmaakt voor de probe die hem verwijdert.
	// Een nieuwe download vervangt de vorige van dezelfde versie, dus elke probe
	// maakt de zijne.
	readyDownload func() string
	freshDownload func() string

	// S20.4: een nieuwe geschiedenisregel van de owner, voor regel 78.
	freshHistoryEntry func() string

	// S19: een privélijst van de owner per soort, en een verse voor de probe die
	// hem verwijdert.
	collectionID    string
	playlistID      string
	freshCollection func() string
	freshPlaylist   func() string

	// S2.4: de laatste scan van libraryID, een afgeronde job (cancel geeft 409)
	// en een pending scanjob met dedupe scan:<libraryID> (POST /scan geeft
	// herhaalbaar 409, retry laat hem ongemoeid en geeft 200).
	scanID       string
	doneJobID    string
	pendingJobID string

	// S25: een geslaagde en een mislukte back-up in het register, zonder bestand.
	// De probes komen niet verder dan de bevestiging of de statuscontrole, dus
	// een bestand is niet nodig. clearBackupJobs haalt een wachtende back-upjob
	// weg, zodat de tweede rol die POST /backups doet niet op de dedupe van de
	// eerste stukloopt.
	okBackupID      string
	failedBackupID  string
	clearBackupJobs func()
}

const (
	roleOwner      = "owner"
	roleAdmin      = "admin"
	roleMember     = "member"
	roleRestricted = "restricted"
)

// missingSession is het pad van een omzetsessie die niet bestaat, met dezelfde
// staart als de probe.
func missingSession(tail string) func(*matrixFixture) string {
	return func(*matrixFixture) string {
		return "/pleya/v1/playback/sessions/" + id.New().String() + tail
	}
}

func missingList(resource, tail string) func(*matrixFixture) string {
	return func(*matrixFixture) string {
		return "/pleya/v1/" + resource + "/" + id.New().String() + tail
	}
}

func missingDownload(tail string) func(*matrixFixture) string {
	return func(*matrixFixture) string {
		return "/pleya/v1/downloads/" + id.New().String() + tail
	}
}

// ownerOnly is de uitkomstenset van een resource die van de aanvrager zelf is:
// alleen de owner (de gebruiker die de fixture aanmaakte) krijgt antwoord, ook
// een beheerder krijgt de canonieke weigering.
func ownerOnly() map[string]outcome {
	return map[string]outcome{roleOwner: answers, roleAdmin: refused, roleMember: refused, roleRestricted: refused}
}

// adminSurface is de uitkomstenset van een oppervlak dat alleen de adminklasse
// hoort te zien: de twee rollen erbinnen krijgen antwoord, de twee erbuiten de
// canonieke weigering.
func adminSurface() map[string]outcome {
	return map[string]outcome{
		roleOwner: answers, roleAdmin: answers,
		roleMember: refused, roleRestricted: refused,
	}
}

// everyRole is de uitkomstenset van een endpoint dat over de aanvrager zelf
// gaat: er valt niets te raden, dus niemand wordt geweigerd.
func everyRole() map[string]outcome {
	return map[string]outcome{
		roleOwner: answers, roleAdmin: answers,
		roleMember: answers, roleRestricted: answers,
	}
}

func noBody(*matrixFixture) any { return nil }

func fixedPath(p string) func(*matrixFixture) string {
	return func(*matrixFixture) string { return p }
}

// matrixProbes zijn de regels 16 tot en met 26 van de autorisatiematrix.
//
// Regel 27 staat in originProbes hieronder; matrixCoverage bewaakt dat de twee
// tabellen samen de hele matrix vanaf regel 16 dekken.
func matrixProbes() []matrixProbe {
	return []matrixProbe{
		{row: 16, name: "GET /settings", method: http.MethodGet,
			path: fixedPath("/pleya/v1/settings"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 16, name: "PATCH /settings", method: http.MethodPatch,
			path: fixedPath("/pleya/v1/settings"),
			body: func(*matrixFixture) any { return map[string]any{"server_name": "Kelder"} },
			ok:   http.StatusOK, expect: adminSurface()},

		// Regel 17 is de enige waar het endpoint zelf voor iedereen antwoordt en
		// alleen de velden met de klasse meebewegen. Welke velden dat zijn is de
		// vraag van server_admin_test.go; hier gaat het erom dat een lid geen
		// weigering krijgt.
		{row: 17, name: "GET /server", method: http.MethodGet,
			path: fixedPath("/pleya/v1/server"), body: noBody,
			ok: http.StatusOK, expect: everyRole()},

		{row: 18, name: "GET /server/environment", method: http.MethodGet,
			path: fixedPath("/pleya/v1/server/environment"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 19, name: "GET /server/log", method: http.MethodGet,
			path: fixedPath("/pleya/v1/server/log"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 20, name: "POST /server/connectivity-check", method: http.MethodPost,
			path: fixedPath("/pleya/v1/server/connectivity-check"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},

		// Regel 21 blijft op de bevestigingsfout staan. De geslaagde handeling
		// trekt elke sessie in, en dan zijn de rollen die er nog aan moeten
		// komen hun token kwijt; TestRotateSigningKeyInvalidatesEveryToken doet
		// die weg in een eigen omgeving. Wat deze probe meet is onveranderd:
		// een lid komt niet eens tot de bevestiging.
		{row: 21, name: "POST /server/rotate-signing-key", method: http.MethodPost,
			path: fixedPath("/pleya/v1/server/rotate-signing-key"),
			body: func(*matrixFixture) any { return map[string]string{"confirm": "nee"} },
			ok:   http.StatusConflict, expect: adminSurface()},

		{row: 22, name: "GET /users/me", method: http.MethodGet,
			path: fixedPath("/pleya/v1/users/me"), body: noBody,
			ok: http.StatusOK, expect: everyRole()},

		// Regel 107: een ticket over de aanvrager zelf; er staat geen doel in
		// de aanvraag, dus niemand wordt geweigerd (DEC-207).
		{row: 107, name: "POST /companion/ticket", method: http.MethodPost,
			path: fixedPath("/pleya/v1/companion/ticket"),
			body: func(*matrixFixture) any {
				return map[string]string{"device_key": "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"}
			},
			ok: http.StatusOK, expect: everyRole()},

		{row: 23, name: "GET /stream-sessions", method: http.MethodGet,
			path: fixedPath("/pleya/v1/stream-sessions"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},

		// Regel 24 en 25, elk als twee probes: zonder user_id gaat het over de
		// aanvrager zelf en antwoordt elke rol; met user_id van een ander is het
		// een beheerhandeling en geldt de 404-regel weer.
		{row: 24, name: "POST /auth/api-tokens op zichzelf", method: http.MethodPost,
			path: fixedPath("/pleya/v1/auth/api-tokens"),
			body: func(*matrixFixture) any {
				return map[string]any{"name": "eigen", "scope": "read"}
			},
			ok: http.StatusCreated, expect: everyRole()},
		{row: 24, name: "POST /auth/api-tokens op een ander", method: http.MethodPost,
			path: fixedPath("/pleya/v1/auth/api-tokens"),
			body: func(f *matrixFixture) any {
				return map[string]any{"name": "namens", "scope": "read", "user_id": f.other.String()}
			},
			ok: http.StatusCreated, expect: adminSurface()},
		{row: 25, name: "GET /auth/api-tokens op zichzelf", method: http.MethodGet,
			path: fixedPath("/pleya/v1/auth/api-tokens"), body: noBody,
			ok: http.StatusOK, expect: everyRole()},
		{row: 25, name: "GET /auth/api-tokens op een ander", method: http.MethodGet,
			path: func(f *matrixFixture) string {
				return "/pleya/v1/auth/api-tokens?user_id=" + f.other.String()
			},
			body: noBody, ok: http.StatusOK, expect: adminSurface()},

		{row: 26, name: "GET /audit", method: http.MethodGet,
			path: fixedPath("/pleya/v1/audit"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},

		// Regels 28 tot en met 30 zijn S2.2 (J.3 venster 2). POST krijgt bij
		// elke aanroep een verse titel en root_path (id.New() erin): dezelfde
		// probe draait voor owner en admin allebei, en een tweede aanmaak met
		// dezelfde titel zou op library.slug_taken stuklopen in plaats van op
		// de rolcontrole die hier gemeten wordt. PATCH gebruikt de bestaande
		// bibliotheek en is idempotent (dezelfde titel opnieuw zetten). DELETE
		// blijft op de bevestigingsfout staan, hetzelfde patroon als regel 21:
		// een fout confirm laat de bibliotheek intact, dus de probe is
		// herhaalbaar voor owner én admin zonder de fixture leeg te trekken.
		{row: 28, name: "POST /libraries", method: http.MethodPost,
			path: fixedPath("/pleya/v1/libraries"),
			body: func(*matrixFixture) any {
				uniq := id.New().String()
				return map[string]any{
					"title": "Matrixprobe " + uniq, "kind": "movies",
					"root_paths": []string{"/media/matrix-" + uniq},
				}
			},
			ok: http.StatusCreated, expect: adminSurface()},
		{row: 29, name: "PATCH /libraries/{id}", method: http.MethodPatch,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID },
			body: func(*matrixFixture) any { return map[string]any{"title": "Films"} },
			ok:   http.StatusOK, expect: adminSurface()},
		{row: 30, name: "DELETE /libraries/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID },
			body: func(*matrixFixture) any { return map[string]string{"confirm": "nee"} },
			ok:   http.StatusConflict, expect: adminSurface()},
		{row: 31, name: "GET /storage/roots", method: http.MethodGet,
			path: fixedPath("/pleya/v1/storage/roots"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 32, name: "POST /storage/roots/recheck", method: http.MethodPost,
			path: fixedPath("/pleya/v1/storage/roots/recheck"), body: noBody,
			ok: http.StatusAccepted, expect: adminSurface()},

		{row: 33, name: "POST /libraries/{id}/scan", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/scan" },
			body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		// Bibliotheekonderhoud (DEC-209). Legen deelt de dedupe key
		// van de scan, dus de wachtende scanjob van de fixture geeft owner en
		// admin elke keer dezelfde 409 en er wordt niets verwijderd.
		{row: 108, name: "POST /libraries/{id}/empty-trash", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/empty-trash" },
			body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		{row: 109, name: "POST /libraries/{id}/refresh-metadata", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/refresh-metadata" },
			body: noBody, ok: http.StatusAccepted, expect: adminSurface()},
		// Metadata per titel (DEC-210): dezelfde ronde als regel 109, voor de
		// film of serie van één item.
		{row: 111, name: "POST /items/{id}/refresh-metadata", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/refresh-metadata" },
			body: noBody, ok: http.StatusAccepted, expect: adminSurface()},
		// Regel 112: een titel met zijn bestanden wissen (DEC-212). In de
		// matrixomgeving staat de functie uit, dus owner en admin komen tot de
		// 409 library.media_delete_unavailable en er gaat niets weg; member en
		// restricted zien de film wel, maar zonder manage: 403, zoals downloaden.
		{row: 112, name: "DELETE /items/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID },
			body: noBody, ok: http.StatusConflict,
			expect: map[string]outcome{
				roleOwner: answers, roleAdmin: answers, roleMember: deleteNotPermitted, roleRestricted: deleteNotPermitted,
			}},
		{row: 34, name: "GET /scans", method: http.MethodGet,
			path: fixedPath("/pleya/v1/scans"), body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 35, name: "GET /scans/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/scans/" + f.scanID },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 36, name: "GET /jobs", method: http.MethodGet,
			path: fixedPath("/pleya/v1/jobs"), body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 37, name: "POST /jobs/{id}/cancel", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/jobs/" + f.doneJobID + "/cancel" },
			body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		{row: 38, name: "POST /jobs/{id}/retry", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/jobs/" + f.pendingJobID + "/retry" },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		// Adopt op de fixturebibliotheek: die is db-beheerd (row 29 patcht hem), dus
		// elke rol met toegang krijgt hier dezelfde herhaalbare 409, en de probe
		// verandert niets aan de fixture. Het functionele pad staat in
		// handlers_admin_libraries_test.go.
		{row: 40, name: "POST /libraries/{id}/adopt", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/adopt" },
			body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		{row: 41, name: "GET /libraries/{id}/metadata-coverage", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/metadata-coverage" },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 42, name: "GET /metadata/attention", method: http.MethodGet,
			path: fixedPath("/pleya/v1/metadata/attention"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 102, name: "GET /items/{id}/metadata", method: http.MethodGet, path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/metadata" }, body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 103, name: "PUT /items/{id}/overrides", method: http.MethodPut, path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/overrides" }, body: func(*matrixFixture) any { return map[string]string{"summary": "synthetic"} }, ok: http.StatusOK, expect: adminSurface()},
		{row: 105, name: "GET /items/{id}/artwork-candidates", method: http.MethodGet, path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/artwork-candidates" }, body: noBody, ok: http.StatusServiceUnavailable, expect: adminSurface()},
		{row: 106, name: "PUT /items/{id}/artwork", method: http.MethodPut, path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/artwork" }, body: func(*matrixFixture) any { return map[string]any{} }, ok: http.StatusServiceUnavailable, expect: adminSurface()},
		{row: 104, name: "DELETE /items/{id}/overrides/{field}", method: http.MethodDelete, path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/overrides/summary" }, body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		{row: 99, name: "GET /items/{id}/metadata-search", method: http.MethodGet,
			path: func(f *matrixFixture) string {
				return "/pleya/v1/items/" + f.itemID + "/metadata-search?title=Synthetic"
			},
			body: noBody, ok: http.StatusServiceUnavailable, expect: adminSurface()},
		{row: 100, name: "GET /items/{id}/metadata-candidates/{external_id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/metadata-candidates/1" },
			body: noBody, ok: http.StatusServiceUnavailable, expect: adminSurface()},
		{row: 101, name: "GET /items/{id}/metadata-candidate-artwork", method: http.MethodGet,
			path: func(f *matrixFixture) string {
				return "/pleya/v1/items/" + f.itemID + "/metadata-candidate-artwork?role=poster&ref=/synthetic.png"
			},
			body: noBody, ok: http.StatusServiceUnavailable, expect: adminSurface()},
		{row: 98, name: "GET /items/{id}/metadata-match", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/metadata-match" },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 43, name: "PUT /items/{id}/metadata-match", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/metadata-match" },
			body: func(*matrixFixture) any { return map[string]string{"external_id": "603"} },
			ok:   http.StatusAccepted, expect: adminSurface()},
		{row: 44, name: "DELETE /items/{id}/metadata-match", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/metadata-match" },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 45, name: "GET /libraries/{id}/facets", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/libraries/" + f.libraryID + "/facets" },
			body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 46, name: "POST /playback/plan", method: http.MethodPost,
			path: fixedPath("/pleya/v1/playback/plan"),
			body: func(f *matrixFixture) any { return map[string]string{"item_id": f.itemID} },
			ok:   http.StatusOK, expect: everyRole()},
		// Regel 47 tot en met 49: een omzetsessie is van wie hem startte, voor
		// de rest van de wereld (ook een beheerder) onvindbaar. De DELETE staat
		// als laatste, want hij beëindigt de sessie voor de rest van de ronde.
		{row: 47, name: "POST /playback/sessions/{id}/heartbeat", method: http.MethodPost,
			path: func(f *matrixFixture) string {
				return "/pleya/v1/playback/sessions/" + f.playbackSessionID + "/heartbeat"
			},
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(), missing: missingSession("/heartbeat")},
		{row: 49, name: "GET /playback/sessions/{id}/{file}", method: http.MethodGet,
			path: func(f *matrixFixture) string {
				return "/pleya/v1/playback/sessions/" + f.playbackSessionID + "/index.m3u8"
			},
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingSession("/index.m3u8")},
		{row: 48, name: "DELETE /playback/sessions/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/playback/sessions/" + f.playbackSessionID },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(), missing: missingSession("")},
		// Regel 50 en 51: het beheer van omzetsessies is klasse admin.
		{row: 50, name: "GET /transcode-sessions", method: http.MethodGet,
			path: fixedPath("/pleya/v1/transcode-sessions"), body: noBody,
			ok: http.StatusOK, expect: adminSurface()},
		{row: 51, name: "DELETE /transcode-sessions/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/transcode-sessions/" + f.freshSession() },
			body: noBody, ok: http.StatusNoContent, expect: adminSurface()},
		// Regel 52 tot en met 60: de persoonlijke laag (S20) is voor wie het item
		// mag zien. Member en restricted hebben leesrecht op de fixturebibliotheek.
		{row: 52, name: "GET /history", method: http.MethodGet,
			path: fixedPath("/pleya/v1/history"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 77, name: "DELETE /history", method: http.MethodDelete,
			path: fixedPath("/pleya/v1/history"), body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		{row: 78, name: "DELETE /history/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/history/" + f.freshHistoryEntry() },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(),
			missing: func(*matrixFixture) string { return "/pleya/v1/history/" + id.New().String() }},
		{row: 79, name: "GET /ratings", method: http.MethodGet,
			path: fixedPath("/pleya/v1/ratings"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		// Regel 80 tot en met 97: verzamelingen en afspeellijsten (S19). De lijsten in
		// de fixture zijn privé en van de owner, dus zelfs een beheerder krijgt 404.
		{row: 80, name: "GET /collections", method: http.MethodGet,
			path: fixedPath("/pleya/v1/collections"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 81, name: "POST /collections", method: http.MethodPost,
			path: fixedPath("/pleya/v1/collections"), body: func(*matrixFixture) any { return map[string]string{"title": "Nieuw"} },
			ok: http.StatusCreated, expect: everyRole()},
		{row: 82, name: "GET /collections/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingList("collections", "")},
		{row: 83, name: "PATCH /collections/{id}", method: http.MethodPatch,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID },
			body: func(*matrixFixture) any { return map[string]string{"title": "Anders"} },
			ok:   http.StatusOK, expect: ownerOnly(), missing: missingList("collections", "")},
		{row: 85, name: "GET /collections/{id}/items", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID + "/items" },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingList("collections", "/items")},
		{row: 86, name: "PUT /collections/{id}/items", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID + "/items" },
			body: func(f *matrixFixture) any { return map[string][]string{"item_ids": {f.itemID}} },
			ok:   http.StatusNoContent, expect: ownerOnly(), missing: missingList("collections", "/items")},
		{row: 87, name: "POST /collections/{id}/items", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID + "/items" },
			body: func(f *matrixFixture) any { return map[string][]string{"item_ids": {f.itemID}} },
			ok:   http.StatusNoContent, expect: ownerOnly(), missing: missingList("collections", "/items")},
		{row: 88, name: "DELETE /collections/{id}/items/{item}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.collectionID + "/items/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(),
			missing: func(f *matrixFixture) string {
				return "/pleya/v1/collections/" + id.New().String() + "/items/" + f.itemID
			}},
		{row: 84, name: "DELETE /collections/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/collections/" + f.freshCollection() },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(), missing: missingList("collections", "")},
		{row: 89, name: "GET /playlists", method: http.MethodGet,
			path: fixedPath("/pleya/v1/playlists"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 90, name: "POST /playlists", method: http.MethodPost,
			path: fixedPath("/pleya/v1/playlists"), body: func(*matrixFixture) any { return map[string]string{"title": "Nieuw"} },
			ok: http.StatusCreated, expect: everyRole()},
		{row: 91, name: "GET /playlists/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingList("playlists", "")},
		{row: 92, name: "PATCH /playlists/{id}", method: http.MethodPatch,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID },
			body: func(*matrixFixture) any { return map[string]string{"title": "Anders"} },
			ok:   http.StatusOK, expect: ownerOnly(), missing: missingList("playlists", "")},
		{row: 94, name: "GET /playlists/{id}/items", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID + "/items" },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingList("playlists", "/items")},
		{row: 95, name: "PUT /playlists/{id}/items", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID + "/items" },
			body: func(f *matrixFixture) any { return map[string][]string{"item_ids": {f.itemID}} },
			ok:   http.StatusNoContent, expect: ownerOnly(), missing: missingList("playlists", "/items")},
		{row: 96, name: "POST /playlists/{id}/items", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID + "/items" },
			body: func(f *matrixFixture) any { return map[string][]string{"item_ids": {f.itemID}} },
			ok:   http.StatusNoContent, expect: ownerOnly(), missing: missingList("playlists", "/items")},
		{row: 97, name: "DELETE /playlists/{id}/items/{item}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.playlistID + "/items/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(),
			missing: func(f *matrixFixture) string {
				return "/pleya/v1/playlists/" + id.New().String() + "/items/" + f.itemID
			}},
		{row: 93, name: "DELETE /playlists/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/playlists/" + f.freshPlaylist() },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(), missing: missingList("playlists", "")},
		{row: 53, name: "GET /favorites", method: http.MethodGet,
			path: fixedPath("/pleya/v1/favorites"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 54, name: "PUT /favorites/{id}", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/favorites/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		{row: 55, name: "DELETE /favorites/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/favorites/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		{row: 56, name: "PUT /ratings/{id}", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/ratings/" + f.itemID },
			body: func(*matrixFixture) any { return map[string]int{"rating": 6} }, ok: http.StatusNoContent, expect: everyRole()},
		{row: 57, name: "DELETE /ratings/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/ratings/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		{row: 58, name: "GET /track-preferences/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/track-preferences/" + f.itemID },
			body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 59, name: "PUT /track-preferences/{id}", method: http.MethodPut,
			path: func(f *matrixFixture) string { return "/pleya/v1/track-preferences/" + f.itemID },
			body: func(*matrixFixture) any { return map[string]string{"audio_language": "nld"} }, ok: http.StatusOK, expect: everyRole()},
		{row: 60, name: "DELETE /track-preferences/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/track-preferences/" + f.itemID },
			body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		// Regel 61 tot en met 65: downloads (S23). Wie de bibliotheek mag zien maar
		// niet mag downloaden krijgt 403 in plaats van de 404 van de rest.
		{row: 61, name: "POST /downloads", method: http.MethodPost,
			path: fixedPath("/pleya/v1/downloads"),
			body: func(f *matrixFixture) any { return map[string]string{"item_id": f.itemID} },
			ok:   http.StatusCreated,
			expect: map[string]outcome{
				roleOwner: answers, roleAdmin: answers, roleMember: notPermitted, roleRestricted: notPermitted,
			}},
		{row: 62, name: "GET /downloads", method: http.MethodGet,
			path: fixedPath("/pleya/v1/downloads"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 63, name: "GET /downloads/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/downloads/" + f.readyDownload() },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingDownload("")},
		{row: 64, name: "GET /downloads/{id}/file", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/downloads/" + f.readyDownload() + "/file" },
			body: noBody, ok: http.StatusOK, expect: ownerOnly(), missing: missingDownload("/file")},
		{row: 65, name: "DELETE /downloads/{id}", method: http.MethodDelete,
			path: func(f *matrixFixture) string { return "/pleya/v1/downloads/" + f.freshDownload() },
			body: noBody, ok: http.StatusNoContent, expect: ownerOnly(), missing: missingDownload("")},
		// Regel 66 tot en met 70: back-up en restore (venster 7, S25), klasse admin.
		// Verify staat op een mislukte back-up en restore op een foute
		// bevestiging, hetzelfde patroon als regel 21: herhaalbaar voor owner én
		// admin zonder iets te wijzigen.
		{row: 66, name: "GET /backups", method: http.MethodGet,
			path: fixedPath("/pleya/v1/backups"), body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 67, name: "POST /backups", method: http.MethodPost,
			path: func(f *matrixFixture) string { f.clearBackupJobs(); return "/pleya/v1/backups" },
			body: noBody, ok: http.StatusAccepted, expect: adminSurface()},
		{row: 68, name: "GET /backups/{id}", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/backups/" + f.okBackupID },
			body: noBody, ok: http.StatusOK, expect: adminSurface()},
		{row: 69, name: "POST /backups/{id}/verify", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/backups/" + f.failedBackupID + "/verify" },
			body: noBody, ok: http.StatusConflict, expect: adminSurface()},
		{row: 70, name: "POST /backups/{id}/restore", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/backups/" + f.okBackupID + "/restore" },
			body: func(*matrixFixture) any { return map[string]string{"confirm": "nee"} },
			ok:   http.StatusConflict, expect: adminSurface()},
		{row: 71, name: "GET /users/me/memory", method: http.MethodGet, path: fixedPath("/pleya/v1/users/me/memory"), body: noBody, ok: http.StatusOK, expect: map[string]outcome{roleOwner: answers, roleAdmin: answers, roleMember: answers, roleRestricted: memoryDenied}},
		{row: 72, name: "PUT /users/me/memory", method: http.MethodPut, path: fixedPath("/pleya/v1/users/me/memory"), body: func(*matrixFixture) any { return map[string]any{} }, ok: http.StatusBadRequest, expect: map[string]outcome{roleOwner: answers, roleAdmin: answers, roleMember: answers, roleRestricted: memoryDenied}},
		{row: 73, name: "POST /users/me/memory/clear", method: http.MethodPost, path: fixedPath("/pleya/v1/users/me/memory/clear"), body: func(*matrixFixture) any { return map[string]any{} }, ok: http.StatusBadRequest, expect: map[string]outcome{roleOwner: answers, roleAdmin: answers, roleMember: answers, roleRestricted: memoryDenied}},
		// Regel 74 tot en met 76: activiteit van het huishouden. Elke rol krijgt
		// antwoord, en dat is de regel: een implementatie die hier requireAdmin
		// zet blijft voor owner en admin groen en breekt voor de rest. Wat een
		// restricted gebruiker in dat antwoord ziet staat in activity_test.go.
		{row: 74, name: "GET /items/{id}/activity", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/activity" },
			body: noBody, ok: http.StatusOK, expect: everyRole()},
		// Regel 114 en 115: verwante titels en de titels van één persoon (9.4d).
		// Elke rol krijgt antwoord; wat erin staat is per profiel begrensd, en dat
		// bewijst title_facts_api_test.go.
		{row: 114, name: "GET /items/{id}/related", method: http.MethodGet,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/related" },
			body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 115, name: "GET /people/{person}/items", method: http.MethodGet,
			path: fixedPath("/pleya/v1/people/tmdb:6384/items"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		// Regel 116: de eigen streamsessie teruggeven. Elke rol krijgt 204, ook
		// voor een sessie die niet bestaat of van een ander is; wat er dan niet
		// gebeurt bewijst stream_device_limit_test.go.
		{row: 116, name: "DELETE /auth/stream-session/{id}", method: http.MethodDelete,
			path: fixedPath("/pleya/v1/auth/stream-session/0198f2b1-2222-7000-8000-0000000000aa"),
			body: noBody, ok: http.StatusNoContent, expect: everyRole()},
		{row: 75, name: "GET /users/me/activity-sharing", method: http.MethodGet,
			path: fixedPath("/pleya/v1/users/me/activity-sharing"), body: noBody, ok: http.StatusOK, expect: everyRole()},
		{row: 76, name: "PUT /users/me/activity-sharing", method: http.MethodPut,
			path: fixedPath("/pleya/v1/users/me/activity-sharing"),
			body: func(*matrixFixture) any { return map[string]bool{"share_activity": true} },
			ok:   http.StatusOK, expect: everyRole()},
		// Regel 110: een item met alles eronder markeren (DEC-210). Over de
		// eigen kijkstatus; member en restricted hebben leesrecht op de film.
		{row: 110, name: "POST /items/{id}/watch-state", method: http.MethodPost,
			path: func(f *matrixFixture) string { return "/pleya/v1/items/" + f.itemID + "/watch-state" },
			body: func(*matrixFixture) any {
				return map[string]string{"session_id": "matrix", "explicit_action": "mark_watched"}
			},
			ok: http.StatusOK, expect: everyRole()},
		{row: 39, name: "GET /watch-history", method: http.MethodGet,
			path: fixedPath("/pleya/v1/watch-history"), body: noBody, ok: http.StatusOK, expect: adminSurface()},
	}
}

// canonicalNotFound is de referentie waar elke weigering op de identiteitsas
// byte-gelijk aan moet zijn: een beheerhandeling op een id dat niet bestaat,
// gedaan door de owner.
//
// De tweede helft van deze functie is de consolidatie. Vóór S1.7 vergeleken
// vijf tests met de weigering van diezelfde handeling op een *bestaande*
// gebruiker door een lid, terwijl K rij 2 het niet-bestaande id noemt. Dat de
// twee gelijk zijn is precies wat de 404-regel belooft, en het staat nu één
// keer opgeschreven in plaats van vier keer half.
func (e *env) canonicalNotFound() string {
	e.t.Helper()

	missing := e.do(http.MethodPatch, "/pleya/v1/users/"+id.New().String(),
		map[string]string{"role": "admin"})
	if missing.Code != http.StatusNotFound {
		e.t.Fatalf("PATCH op een niet-bestaand id gaf %d, verwacht 404: %s",
			missing.Code, missing.Body.String())
	}

	member := e.tokenFor(e.createUser("member", "referentie-lid"))
	existing := e.createUser("member", "referentie-doel")
	forbidden := e.do(http.MethodPatch, "/pleya/v1/users/"+existing.String(),
		map[string]string{"role": "admin"}, asUser(member))
	if forbidden.Body.String() != missing.Body.String() {
		e.t.Fatalf("de weigering van een bestaande gebruiker verschilt van die van een niet-bestaand id:\n%s\n%s",
			forbidden.Body.String(), missing.Body.String())
	}
	return missing.Body.String()
}

func newMatrixFixture(e *env) *matrixFixture {
	e.t.Helper()

	f := &matrixFixture{
		tokens: map[string]string{roleOwner: e.access},
		self:   map[string]id.ID{},
	}
	for _, role := range []string{roleAdmin, roleMember, roleRestricted} {
		uid := e.createUser(role, "matrix-"+role)
		f.self[role] = uid
		f.tokens[role] = e.tokenFor(uid)
	}
	// Het doel van een beheerhandeling op een ander: een gebruiker die niemand
	// in de tabel zelf is, zodat "op een ander" ook voor de owner een ander is.
	f.other = e.createUser("member", "matrix-doel")
	// Een bestaande bibliotheek voor de PATCH/DELETE-probes van S2.2 (regel 29
	// en 30): e.libs[0] is "films", door newEnv zelf gesynct.
	f.libraryID = e.libs[0].ID.String()
	e.markDBManaged(e.t, f.libraryID)
	// Leesrecht op die bibliotheek voor de rollen die het niet vanzelf hebben,
	// voor de routes van klasse authenticated met bibliotheekautorisatie
	// (regel 45). De admin-routes kijken niet naar dit recht.
	for _, role := range []string{roleMember, roleRestricted} {
		e.grantLibrary(f.self[role], e.libs[0].ID, "view")
	}

	ctx := context.Background()
	// Een bestaande film voor de metadatacorrecties (regel 43 en 44).
	if err := e.pool.QueryRow(ctx, `SELECT id FROM media_items WHERE kind = 'movie' ORDER BY id LIMIT 1`).Scan(&f.itemID); err != nil {
		e.t.Fatalf("een fixturefilm zoeken: %v", err)
	}
	runID, _, _, err := e.store.LatestScanRun(ctx, e.libs[0].ID)
	if err != nil {
		e.t.Fatalf("laatste scan van de fixturebibliotheek: %v", err)
	}
	f.scanID = runID.String()
	// S23: een klaargezette download van de owner, en een verse per aanroep.
	newDownload := func(prepare bool) string {
		rec := e.do(http.MethodPost, "/pleya/v1/downloads", map[string]string{"item_id": f.itemID}, asUser(f.tokens[roleOwner]))
		if rec.Code != http.StatusCreated {
			e.t.Fatalf("fixturedownload starten gaf %d: %s", rec.Code, rec.Body.String())
		}
		var d api.DownloadWire
		e.decodeInto(rec, &d)
		if prepare {
			e.runDigest(d.ID)
		}
		return d.ID
	}
	f.readyDownload = func() string { return newDownload(true) }
	f.freshDownload = func() string { return newDownload(false) }
	// Zonder omzetter is het een id dat niet bestaat: genoeg voor de probes die
	// alleen de ontbrekende token toetsen.
	f.playbackSessionID = id.New().String()
	f.freshSession = func() string { return id.New().String() }
	if e.hasTranscoder {
		f.freshSession = func() string {
			plan, _ := e.planFor(map[string]any{"item_id": f.itemID, "capabilities": capsWire("vp9")}, http.StatusOK)
			return *plan.SessionID
		}
		f.playbackSessionID = f.freshSession()
	}
	f.freshHistoryEntry = func() string {
		entry := id.New()
		if _, err := e.pool.Exec(ctx, `
			INSERT INTO play_history (id, user_id, item_id, session_id, started_at, last_event_at, start_position_ms, end_position_ms)
			SELECT $1, id, $2, $3, now(), now(), 0, 1000 FROM users WHERE role = 'owner'`, entry, f.itemID, entry.String()); err != nil {
			e.t.Fatal(err)
		}
		return entry.String()
	}
	f.doneJobID = id.New().String()
	if _, err := e.pool.Exec(ctx, `INSERT INTO jobs (id, kind, state, finished_at) VALUES ($1, 'storage_recheck_roots', 'succeeded', now())`, f.doneJobID); err != nil {
		e.t.Fatal(err)
	}
	f.okBackupID, f.failedBackupID = id.New().String(), id.New().String()
	if _, err := e.pool.Exec(ctx, `
		INSERT INTO backups (id, file_name, trigger, status, schema_version, titles, finished_at)
		VALUES ($1, 'pleya-backup-matrix.tar', 'manual', 'ok', 22, 5, now()),
		       ($2, NULL, 'manual', 'failed', NULL, NULL, now())`, f.okBackupID, f.failedBackupID); err != nil {
		e.t.Fatal(err)
	}
	f.clearBackupJobs = func() {
		if _, err := e.pool.Exec(ctx, `DELETE FROM jobs WHERE kind = 'backup_create'`); err != nil {
			e.t.Fatal(err)
		}
	}
	newList := func(resource string) func() string {
		return func() string {
			rec := e.do(http.MethodPost, "/pleya/v1/"+resource, map[string]string{"title": "Fixture"}, asUser(f.tokens[roleOwner]))
			if rec.Code != http.StatusCreated {
				e.t.Fatalf("fixturelijst maken gaf %d: %s", rec.Code, rec.Body.String())
			}
			var created struct {
				ID string `json:"id"`
			}
			e.decodeInto(rec, &created)
			return created.ID
		}
	}
	f.freshCollection, f.freshPlaylist = newList("collections"), newList("playlists")
	f.collectionID, f.playlistID = f.freshCollection(), f.freshPlaylist()
	f.pendingJobID = id.New().String()
	pendingArgs, _ := json.Marshal(api.ScanJobArgs{LibraryID: f.libraryID, Trigger: "manual"})
	if _, err := e.pool.Exec(ctx, `INSERT INTO jobs (id, kind, args, dedupe_key, run_at) VALUES ($1, 'scan_library', $2, $3, now() + interval '1 day')`,
		f.pendingJobID, pendingArgs, "scan:"+f.libraryID); err != nil {
		e.t.Fatal(err)
	}
	return f
}

// TestAuthorizationMatrixRolesOnEveryRouteOfS1 is de drie-rollen-ronde van K
// rij 2, over elke route die S1 heeft toegevoegd.
func TestAuthorizationMatrixRolesOnEveryRouteOfS1(t *testing.T) {
	e, _ := transcodeEnv(t, 16)

	denial := e.canonicalNotFound()
	f := newMatrixFixture(e)

	for _, probe := range matrixProbes() {
		for _, role := range []string{roleOwner, roleAdmin, roleMember, roleRestricted} {
			want, listed := probe.expect[role]
			if !listed {
				t.Fatalf("regel %d, %s: rol %s ontbreekt in de tabel", probe.row, probe.name, role)
			}

			name := fmt.Sprintf("regel%02d/%s/%s", probe.row, probe.name, role)
			t.Run(name, func(t *testing.T) {
				var body any
				if probe.body != nil {
					body = probe.body(f)
				}
				rec := e.do(probe.method, probe.path(f), body, asUser(f.tokens[role]))

				switch want {
				case answers:
					if rec.Code != probe.ok {
						t.Fatalf("gaf %d, wil %d: %s", rec.Code, probe.ok, rec.Body.String())
					}
				case notPermitted:
					if rec.Code != http.StatusForbidden || !strings.Contains(rec.Body.String(), "library.download_not_permitted") {
						t.Fatalf("gaf %d, wil 403 library.download_not_permitted: %s", rec.Code, rec.Body.String())
					}
				case deleteNotPermitted:
					if rec.Code != http.StatusForbidden || !strings.Contains(rec.Body.String(), "library.delete_not_permitted") {
						t.Fatalf("gaf %d, wil 403 library.delete_not_permitted: %s", rec.Code, rec.Body.String())
					}
				case memoryDenied:
					if rec.Code != http.StatusForbidden || !strings.Contains(rec.Body.String(), "memory.not_permitted") {
						t.Fatalf("gaf %d, wil 403 memory.not_permitted", rec.Code)
					}
				case refused:
					if rec.Code != http.StatusNotFound {
						t.Fatalf("gaf %d, wil 404: %s", rec.Code, rec.Body.String())
					}
					reference := denial
					if probe.missing != nil {
						reference = e.do(probe.method, probe.missing(f), body, asUser(f.tokens[roleOwner])).Body.String()
					}
					if rec.Body.String() != reference {
						t.Fatalf("de weigering is niet byte-gelijk aan die van een niet-bestaand id:\n%s\n%s",
							rec.Body.String(), reference)
					}
				}
			})
		}
	}
}

// TestAuthorizationMatrixEveryRouteOfS1NeedsAToken is de tegenhanger van K rij
// 1 op de probes van deze ronde: dezelfde aanvragen zonder credential.
//
// K rij 1 zelf wordt in routes_internal_test.go bewezen, uit de routetabel en
// dus uitputtend. Deze test staat er niet naast als tweede bewering maar als
// voorwaarde bij de tabel hierboven: die vergelijkt 404's met elkaar, en zonder
// deze regel zou hij ook groen zijn wanneer elk pad in de tabel een typefout
// bevatte en de terugval library.not_found antwoordde.
func TestAuthorizationMatrixEveryRouteOfS1NeedsAToken(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	f := newMatrixFixture(e)

	for _, probe := range matrixProbes() {
		var body any
		if probe.body != nil {
			body = probe.body(f)
		}
		rec := e.do(probe.method, probe.path(f), body, withoutAuth)
		if rec.Code != http.StatusUnauthorized {
			t.Errorf("regel %d, %s zonder token gaf %d, wil 401: %s",
				probe.row, probe.name, rec.Code, rec.Body.String())
		}
	}
}

// originProbe is de tweede as: dezelfde tweedeling, maar de actor is een
// herkomst en niet een rol.
type originProbe struct {
	name   string
	expect outcome
}

// TestAuthorizationMatrixOriginsOnCookieMode is matrixregel 27.
//
// Klasse public, dus de rollen zeggen hier niets. Wat de weigering bepaalt is
// de origin, en de canonieke weigering van deze as is 403
// `auth.origin_rejected`. De vier actoren zijn de drie toegestane bronnen uit
// hoofdstuk 17d (same-origin, `web_origin`, een waarde uit `cors_origins`) plus
// de twee die er nooit doorheen komen.
//
// De instellingen worden halverwege gezet, en dat is opzet: zonder de eerste
// helft zou het accepteren erna niets over de instelling bewijzen maar hooguit
// over een controle die te ruim staat.
func TestAuthorizationMatrixOriginsOnCookieMode(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())

	const configuredWeb = "https://pleya.thuis"
	const configuredDev = "http://localhost:5173"

	run := func(t *testing.T, probes []originProbe) {
		t.Helper()
		for _, probe := range probes {
			t.Run("login/"+originLabel(probe.name), func(t *testing.T) {
				want := http.StatusOK
				if probe.expect == refused {
					want = http.StatusForbidden
				}
				rec := e.loginCookieMode("michel", "een-lang-genoeg-wachtwoord", probe.name, want)
				if probe.expect == refused {
					e.expectCode(rec, api.CodeOriginRejected)
				}
			})

			t.Run("refresh/"+originLabel(probe.name), func(t *testing.T) {
				// Elke verversing krijgt een verse cookie. Een geslaagde
				// verversing roteert het geheim, dus hergebruik zou de tweede
				// actor op de rotatie laten stuklopen in plaats van op de
				// origin.
				first := e.loginCookieMode("michel", "een-lang-genoeg-wachtwoord", sameOrigin, http.StatusOK)
				cookie := refreshCookie(t, first)
				if cookie == nil {
					t.Fatal("geen cookie na login")
				}

				opts := []func(*http.Request){withoutAuth, withCookie(cookie)}
				if probe.name != "" {
					opts = append(opts, withHeader("Origin", probe.name))
				}
				rec := e.do(http.MethodPost, refreshPath,
					map[string]string{"credential_mode": "cookie"}, opts...)

				if probe.expect == answers {
					if rec.Code != http.StatusOK {
						t.Fatalf("gaf %d, wil 200: %s", rec.Code, rec.Body.String())
					}
					return
				}
				if rec.Code != http.StatusForbidden {
					t.Fatalf("gaf %d, wil 403: %s", rec.Code, rec.Body.String())
				}
				e.expectCode(rec, api.CodeOriginRejected)
			})
		}
	}

	t.Run("voor de instelling", func(t *testing.T) {
		run(t, []originProbe{
			{sameOrigin, answers},
			{configuredWeb, refused},
			{configuredDev, refused},
			{foreignOrigin, refused},
			{"", refused},
		})
	})

	e.patchSettings(map[string]any{
		"web_origin":   configuredWeb,
		"cors_origins": []string{configuredDev},
	}, http.StatusOK)

	t.Run("na de instelling", func(t *testing.T) {
		run(t, []originProbe{
			{sameOrigin, answers},
			{configuredWeb, answers},
			{configuredDev, answers},
			{foreignOrigin, refused},
			{"", refused},
		})
	})
}

func originLabel(origin string) string {
	if origin == "" {
		return "zonder-origin"
	}
	return strings.NewReplacer("/", "_", ":", "_").Replace(origin)
}

// TestAuthorizationMatrixCoversEveryRowFromSixteen houdt de twee tabellen
// hierboven gelijk aan hoofdstuk 16.4 van de specificatie.
//
// Zonder deze test is de ronde tautologisch: hij bewijst dan alleen iets over
// de regels waar iemand aan gedacht heeft, en een slice die er straks een
// endpoint bij zet zou de matrixregel kunnen schrijven en de test vergeten. K.3
// zegt dat een slice met een nieuw endpoint niet sluit zonder allebei; dit is
// die eis, mechanisch.
//
// Vanaf regel 16 en niet vanaf regel 1: de eerste vijftien zijn de bindende
// matrix van DEC-126 en worden in authorize_test.go, users_test.go en
// sessions_test.go bewezen, elk met een opstelling die niet in deze vorm past.
// Wat S1 heeft toegevoegd begint bij 16, en elke latere slice zet erachteraan.
//
// Dezelfde werkwijze als TestErrorRegisterMatchesTheSpecification, met één
// verschil: die spiegelt hoofdstuk 7.1 met de hand, dit leest hoofdstuk 16.4
// werkelijk. Handmatig spiegelen zou hier niet werken, want dan is de spiegel
// het ding dat je vergeet bij te werken.
func TestAuthorizationMatrixCoversEveryRowFromSixteen(t *testing.T) {
	rows := matrixRowsFromSpecification(t)

	covered := map[int]bool{
		27: true, // TestAuthorizationMatrixOriginsOnCookieMode
		// Regel 113 is geen rolbeslissing maar een bewijs op een public-endpoint, net
		// als 27: refresh_attempt_test.go hier en internal/auth/refresh_attempt_test.go.
		113: true,
	}
	for _, probe := range matrixProbes() {
		covered[probe.row] = true
	}

	for _, row := range rows {
		if row < 16 {
			continue
		}
		if !covered[row] {
			t.Errorf("regel %d van de autorisatiematrix heeft geen probe in deze ronde", row)
		}
	}
	for row := range covered {
		found := false
		for _, r := range rows {
			if r == row {
				found = true
				break
			}
		}
		if !found {
			t.Errorf("regel %d staat in deze ronde maar niet in hoofdstuk 16.4", row)
		}
	}
}

var matrixRowPattern = regexp.MustCompile(`^\|\s*(\d+)\s*\|`)

// matrixRowsFromSpecification leest de regelnummers uit hoofdstuk 16.4 van
// docs/pleya-protocol-v1.md.
func matrixRowsFromSpecification(t *testing.T) []int {
	t.Helper()

	// Dezelfde twee kandidaten als internal/logging/redact_test.go: in de
	// container koppelt scripts/go-tool.sh de wortel op /repo, daarbuiten ligt
	// hij drie mappen omhoog vanaf internal/api.
	candidates := []string{}
	if root := strings.TrimSpace(os.Getenv("PLEYA_REPO_ROOT")); root != "" {
		candidates = append(candidates, filepath.Join(root, "docs", "pleya-protocol-v1.md"))
	}
	candidates = append(candidates, filepath.Join("..", "..", "..", "docs", "pleya-protocol-v1.md"))

	var raw []byte
	for _, path := range candidates {
		data, err := os.ReadFile(path)
		if err == nil {
			raw = data
			break
		}
	}
	if raw == nil {
		// Geen t.Skip. Een overgeslagen dekkingstest is precies de vorm die de
		// rest van dit project bestrijdt: hij oogt groen en meet niets.
		t.Fatalf("de specificatie is niet te vinden; gezocht op %v", candidates)
	}

	var rows []int
	inSection := false
	for _, line := range strings.Split(string(raw), "\n") {
		if strings.HasPrefix(line, "### 16.4") {
			inSection = true
			continue
		}
		if inSection && strings.HasPrefix(line, "#") {
			break
		}
		if !inSection {
			continue
		}
		if m := matrixRowPattern.FindStringSubmatch(line); m != nil {
			n, err := strconv.Atoi(m[1])
			if err != nil {
				continue
			}
			rows = append(rows, n)
		}
	}
	if len(rows) < 27 {
		t.Fatalf("hoofdstuk 16.4 leverde %d regels op; het ontleden klopt niet", len(rows))
	}
	return rows
}
