package migrate_test

import (
	"context"
	"testing"
	"time"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/migrate"
	"github.com/edde746/plezy/pleya_server/internal/testsupport"
)

func TestLoadIsContiguousAndOrdered(t *testing.T) {
	all, err := migrate.Load()
	if err != nil {
		t.Fatalf("Load: %v", err)
	}
	if len(all) == 0 {
		t.Fatal("er zijn geen migraties ingebed")
	}
	for i, m := range all {
		if m.Version != i+1 {
			t.Fatalf("migratie %d staat op plek %d", m.Version, i+1)
		}
		if m.Name == "" || m.SQL == "" || m.Checksum == "" {
			t.Fatalf("migratie %d is niet volledig geladen", m.Version)
		}
	}
	target, err := migrate.Target()
	if err != nil {
		t.Fatalf("Target: %v", err)
	}
	if target < migrate.MinVersion {
		t.Fatalf("target %d ligt onder het minimum %d", target, migrate.MinVersion)
	}
}

func TestRunAppliesAndIsIdempotent(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	first, err := migrate.Run(ctx, pool, nil)
	if err != nil {
		t.Fatalf("eerste ronde: %v", err)
	}
	if first.From != 0 {
		t.Fatalf("verwachtte een leeg schema, kreeg versie %d", first.From)
	}
	target, _ := migrate.Target()
	if first.To != target {
		t.Fatalf("schema staat op %d, verwacht %d", first.To, target)
	}
	if len(first.Applied) != target {
		t.Fatalf("%d migraties toegepast, verwacht %d", len(first.Applied), target)
	}

	second, err := migrate.Run(ctx, pool, nil)
	if err != nil {
		t.Fatalf("tweede ronde: %v", err)
	}
	if len(second.Applied) != 0 {
		t.Fatalf("tweede ronde paste %d migraties toe; migreren hoort idempotent te zijn", len(second.Applied))
	}
}

func TestExpiredRefreshSuccessorCanBePurgedBeforeItsPredecessor(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()
	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}

	now := time.Now().UTC()
	predecessor := auth.HashOpaque("langlevende-voorganger")
	successor := auth.HashOpaque("kortlevende-opvolger")
	if _, err := pool.Exec(ctx, `
		INSERT INTO auth_refresh_tokens (token_hash, issued_at, expires_at)
		VALUES ($1, $3, $4), ($2, $3, $5)`,
		predecessor, successor, now.Add(-2*time.Hour), now.Add(24*time.Hour), now.Add(-time.Hour)); err != nil {
		t.Fatalf("rotatieketen neerzetten: %v", err)
	}
	if _, err := pool.Exec(ctx,
		`UPDATE auth_refresh_tokens SET replaced_by = $2 WHERE token_hash = $1`, predecessor, successor); err != nil {
		t.Fatalf("rotatiekoppeling neerzetten: %v", err)
	}

	purged, err := auth.NewStore(pool).PurgeExpiredRefreshTokens(ctx, now)
	if err != nil {
		t.Fatalf("verlopen opvolger opruimen: %v", err)
	}
	if purged != 1 {
		t.Fatalf("%d tokens opgeruimd, verwacht 1", purged)
	}

	var replacedBy []byte
	if err := pool.QueryRow(ctx,
		`SELECT replaced_by FROM auth_refresh_tokens WHERE token_hash = $1`, predecessor).
		Scan(&replacedBy); err != nil {
		t.Fatalf("voorganger lezen: %v", err)
	}
	if replacedBy != nil {
		t.Fatalf("replaced_by bleef staan na het verwijderen van de opvolger: %x", replacedBy)
	}
}

// Elke tabel die het schema aanmaakt hoort hier te staan, en elke tabel die hier
// staat hoort in het schema. Dat is de drift check uit hoofdstuk 23.1 in
// testvorm: een users- of watch_states-tabel die er stiekem bij komt valt hier om.
func TestSchemaHasExactlyTheExpectedTables(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}

	want := map[string]bool{
		"schema_migrations":   true,
		"server_instance":     true,
		"auth_owner":          true,
		"auth_refresh_tokens": true,
		"libraries":           true,
		"storage_locations":   true,
		"media_items":         true,
		"media_versions":      true,
		"media_files":         true,
		"media_streams":       true,
		"jobs":                true,
		"scan_runs":           true,
		// PS-4, uit DEC-049 en DEC-051.
		"watch_states":    true,
		"stream_sessions": true,
		// PS-9, uit DEC-119, DEC-123 en DEC-125. Wat er nog steeds NIET staat is
		// even belangrijk: geen play_history, geen play_sessions en geen
		// transcode_sessions. De lijst hieronder is uitputtend, dus een tabel
		// die vooruitgebouwd wordt valt hier om.
		"users":               true,
		"sessions":            true,
		"library_permissions": true,
		// S1, uit migratie 0008 (J.6). server_settings bedient GET/PATCH
		// /settings uit deze commit; admin_audit staat er een commit eerder dan
		// zijn schrijfhaak, omdat J.6 beide in hetzelfde migratiebestand zet en
		// 0009 aan een latere slice toebehoort. Wat er nog steeds NIET staat
		// blijft de helft van deze test: geen play_history, geen play_sessions,
		// geen transcode_sessions.
		"server_settings": true,
		"admin_audit":     true,
		// D1, uit pleya-server-loudness-measurement-proposal.md (D0, goedgekeurd). Een
		// zelfstandig werkpakket naast PS-11A, geen onderdeel van de S1/S2-scope
		// hierboven.
		"stream_loudness": true,
		// M2a, migratie 0013: de kandidatenlaag en de artwork-cache van de
		// metadata-provider (S22.1 in kleine vorm).
		"metadata_candidates": true,
		"provider_artwork":    true,
		"artwork_pins":        true, // S22.5: duurzame bronkeuze, geen beeldbytes.
		// S18, migratie 0019: de omzetsessies van PS-8.
		"transcode_sessions": true,
		// S23, migratie 0021: de klaargezette downloads.
		"downloads": true,
		// S25, migratie 0022: het register van back-ups en hersteltests.
		"assistant_memory_states":     true,
		"assistant_memory_facts":      true,
		"assistant_memory_tombstones": true,
		"backups":                     true,
		"backup_restore_tests":        true,
		// S20, migratie 0020: de persoonlijke laag.
		"play_history":      true,
		"favorites":         true,
		"ratings":           true,
		"track_preferences": true,
		// S19, migratie 0026: verzamelingen en afspeellijsten.
		"collections":      true,
		"collection_users": true,
		"collection_items": true,
		"playlists":        true,
		"playlist_items":   true,
		// A-21, migratie 0036: toestelregistratie en afleverwachtrij.
		"push_installations": true,
		"push_deliveries":    true,
		// G1 (Roadmap C-05/S16), migraties 0039 en 0040: operations, akkoorden,
		// passkeys en hun challenges.
		"management_operations": true,
		"management_approvals":  true,
		"webauthn_credentials":  true,
		"webauthn_challenges":   true,
	}

	rows, err := pool.Query(ctx, `
		SELECT table_name FROM information_schema.tables
		WHERE table_schema = current_schema() AND table_type = 'BASE TABLE'
		ORDER BY table_name`)
	if err != nil {
		t.Fatalf("tabellen lezen: %v", err)
	}
	defer rows.Close()

	got := map[string]bool{}
	for rows.Next() {
		var name string
		if err := rows.Scan(&name); err != nil {
			t.Fatal(err)
		}
		got[name] = true
	}
	if err := rows.Err(); err != nil {
		t.Fatal(err)
	}

	for name := range want {
		if !got[name] {
			t.Errorf("tabel %s ontbreekt", name)
		}
	}
	for name := range got {
		if !want[name] {
			t.Errorf("tabel %s staat niet in de scope tot en met S1.2; hoort die hier wel?", name)
		}
	}
}

func TestDatabaseNewerThanBinaryIsRefused(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}
	target, _ := migrate.Target()
	if _, err := pool.Exec(ctx,
		`INSERT INTO schema_migrations (version, name, checksum) VALUES ($1, 'uit_de_toekomst', 'x')`,
		target+1); err != nil {
		t.Fatalf("toekomstige migratie invoegen: %v", err)
	}

	if _, err := migrate.Run(ctx, pool, nil); err == nil {
		t.Fatal("een database die nieuwer is dan de binary hoort geweigerd te worden")
	}
}

// Status is wat de upgrade-guard (S25.4) leest vóór hij migreert: een verse
// database staat op 0, een bijgewerkte op target, en een nieuwere erboven.
func TestStatusReadsTheSchemaWithoutMigrating(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	current, target, err := migrate.Status(ctx, pool)
	if err != nil || current != 0 {
		t.Fatalf("verse database: current %d, fout %v", current, err)
	}
	if _, err := migrate.RunTo(ctx, pool, nil, 5); err != nil {
		t.Fatal(err)
	}
	if current, _, _ = migrate.Status(ctx, pool); current != 5 {
		t.Fatalf("na RunTo 5 staat het schema op %d", current)
	}
	if _, err := pool.Exec(ctx,
		`INSERT INTO schema_migrations (version, name, checksum) VALUES ($1, 'uit_de_toekomst', 'x')`, target+1); err != nil {
		t.Fatal(err)
	}
	if current, _, _ = migrate.Status(ctx, pool); current != target+1 {
		t.Fatalf("een nieuwere database leest als %d, verwacht %d", current, target+1)
	}
}

func TestChangedMigrationIsRefused(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren: %v", err)
	}
	if _, err := pool.Exec(ctx,
		`UPDATE schema_migrations SET checksum = 'iets anders' WHERE version = 1`); err != nil {
		t.Fatalf("checksum wijzigen: %v", err)
	}

	if _, err := migrate.Run(ctx, pool, nil); err == nil {
		t.Fatal("een toegepaste migratie die achteraf gewijzigd is hoort geweigerd te worden")
	}
}

// De NAS draaide 0006 en 0007 vóór ze bewerkt werden (3 okt 2026 weigerde de
// server daarop te starten). Die eerdere checksums horen geaccepteerd te worden,
// en 0012 hoort de foreign key daarna gelijk te trekken.
func TestInstallWithEarlier0006And0007MigratesToHead(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	if _, err := migrate.RunTo(ctx, pool, nil, 7); err != nil {
		t.Fatalf("migreren naar 7: %v", err)
	}
	if _, err := pool.Exec(ctx, `
		ALTER TABLE auth_refresh_tokens
			DROP CONSTRAINT auth_refresh_tokens_replaced_by_fkey,
			ADD CONSTRAINT auth_refresh_tokens_replaced_by_fkey
				FOREIGN KEY (replaced_by) REFERENCES auth_refresh_tokens (token_hash);
		UPDATE schema_migrations SET checksum = 'c5fdb87d0952cfe0331cdbb58df3fa27ec28762e42dc130255af6746e3ebf329' WHERE version = 6;
		UPDATE schema_migrations SET checksum = '10ba55ada813febfd493f9995b757dc797718c7b700fc8c538e814e9af1e8c2b' WHERE version = 7;`); err != nil {
		t.Fatalf("NAS-stand naspelen: %v", err)
	}

	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren vanaf de NAS-stand: %v", err)
	}
	var onDelete string
	if err := pool.QueryRow(ctx, `
		SELECT confdeltype::text FROM pg_constraint
		WHERE conname = 'auth_refresh_tokens_replaced_by_fkey'`).Scan(&onDelete); err != nil {
		t.Fatalf("foreign key lezen: %v", err)
	}
	if onDelete != "n" {
		t.Fatalf("replaced_by ON DELETE = %q, verwacht SET NULL (n)", onDelete)
	}
}

// TestMigration0007MigratesLegacySessions dekt DEC-125: elke actieve
// refreshketen krijgt zijn eigen legacy-sessie, gebonden aan de overgezette
// owner, met device_id NULL en een vaste plaatshouder als naam. Een verlopen
// keten krijgt bewust geen sessie; dat is geschiedenis.
func TestMigration0007MigratesLegacySessions(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	// Eerst tot en met 0006, zoals een bestaande NAS: geen users, geen
	// sessions, wel een voltooide setup en refreshketens zonder apparaatkolom.
	if _, err := migrate.RunTo(ctx, pool, nil, 6); err != nil {
		t.Fatalf("migreren tot 6: %v", err)
	}

	now := time.Now().UTC()
	if _, err := pool.Exec(ctx, `
		INSERT INTO auth_owner (id, username, password_hash, setup_completed_at, created_at, updated_at)
		VALUES (1, 'michel', 'hash-van-toen', $1, $1, $1)`, now); err != nil {
		t.Fatalf("owner neerzetten: %v", err)
	}

	hashActiveA := auth.HashOpaque("keten-a")
	hashActiveB := auth.HashOpaque("keten-b")
	hashExpired := auth.HashOpaque("keten-verlopen")
	if _, err := pool.Exec(ctx, `
		INSERT INTO auth_refresh_tokens (token_hash, issued_at, expires_at)
		VALUES ($1, $4, $5), ($2, $4, $5), ($3, $4, $6)`,
		hashActiveA, hashActiveB, hashExpired,
		now, now.Add(24*time.Hour), now.Add(-time.Hour)); err != nil {
		t.Fatalf("refreshketens neerzetten: %v", err)
	}

	result, err := migrate.Run(ctx, pool, nil)
	if err != nil {
		t.Fatalf("migreren naar 0007: %v", err)
	}
	if result.To < 7 {
		t.Fatalf("schema staat op %d, verwacht minimaal 7", result.To)
	}

	var ownerCount int
	var ownerID string
	if err := pool.QueryRow(ctx,
		`SELECT count(*), max(id::text) FROM users WHERE role = 'owner'`).
		Scan(&ownerCount, &ownerID); err != nil {
		t.Fatal(err)
	}
	if ownerCount != 1 {
		t.Fatalf("er staan %d owner-rijen, verwacht precies 1", ownerCount)
	}

	sessionOf := func(hash []byte) *string {
		var sid *string
		if err := pool.QueryRow(ctx,
			`SELECT session_id::text FROM auth_refresh_tokens WHERE token_hash = $1`, hash).
			Scan(&sid); err != nil {
			t.Fatal(err)
		}
		return sid
	}

	sessionA, sessionB, sessionExpired := sessionOf(hashActiveA), sessionOf(hashActiveB), sessionOf(hashExpired)
	if sessionA == nil || sessionB == nil {
		t.Fatal("een actieve refreshketen kreeg geen legacy-sessie")
	}
	if *sessionA == *sessionB {
		t.Fatal("twee onafhankelijke ketens deelden dezelfde sessie; hun revoke-domeinen lopen nu door elkaar")
	}
	if sessionExpired != nil {
		t.Fatal("een verlopen keten kreeg een sessie; dat is geschiedenis en hoeft er geen")
	}

	for _, sid := range []string{*sessionA, *sessionB} {
		var userID, deviceName string
		var deviceID *string
		if err := pool.QueryRow(ctx,
			`SELECT user_id::text, device_id, device_name FROM sessions WHERE id = $1`, sid).
			Scan(&userID, &deviceID, &deviceName); err != nil {
			t.Fatalf("legacy-sessie %s: %v", sid, err)
		}
		if userID != ownerID {
			t.Fatalf("legacy-sessie %s hoort bij gebruiker %s, verwacht de owner %s", sid, userID, ownerID)
		}
		if deviceID != nil {
			t.Fatalf("legacy-sessie %s draagt een verzonnen device_id: %v", sid, *deviceID)
		}
		if deviceName != "Legacy device" {
			t.Fatalf("legacy-sessie %s heeft device_name %q, verwacht de vaste plaatshouder", sid, deviceName)
		}
	}
}

// TestLegacySessionReuseIsIsolated dekt de kern van DEC-123: de
// reuse-intrekking op een refreshketen is sessie-scoped. Vóór PS-9 trok
// hergebruik van een keten ALLE refreshtokens in (er was geen apparaatkolom);
// met een sessie per keten raakt hergebruik van A keten B niet meer.
func TestLegacySessionReuseIsIsolated(t *testing.T) {
	pool := testsupport.Pool(t)
	ctx := context.Background()

	if _, err := migrate.RunTo(ctx, pool, nil, 6); err != nil {
		t.Fatalf("migreren tot 6: %v", err)
	}

	now := time.Now().UTC()
	if _, err := pool.Exec(ctx, `
		INSERT INTO auth_owner (id, username, password_hash, setup_completed_at, created_at, updated_at)
		VALUES (1, 'michel', 'hash-van-toen', $1, $1, $1)`, now); err != nil {
		t.Fatalf("owner neerzetten: %v", err)
	}

	hashA := auth.HashOpaque("toestel-a")
	hashB := auth.HashOpaque("toestel-b")
	if _, err := pool.Exec(ctx, `
		INSERT INTO auth_refresh_tokens (token_hash, issued_at, expires_at)
		VALUES ($1, $3, $4), ($2, $3, $4)`,
		hashA, hashB, now, now.Add(24*time.Hour)); err != nil {
		t.Fatalf("refreshketens neerzetten: %v", err)
	}

	if _, err := migrate.Run(ctx, pool, nil); err != nil {
		t.Fatalf("migreren naar 0007: %v", err)
	}

	store := auth.NewStore(pool)

	// Keten A roteert eenmaal normaal.
	newHashA1 := auth.HashOpaque("toestel-a-rotatie-1")
	outcome, _, _, err := store.RotateRefreshToken(ctx, hashA, newHashA1, now.Add(2*time.Hour), now.Add(time.Minute), 0)
	if err != nil || outcome != auth.RefreshOK {
		t.Fatalf("eerste rotatie van keten A: outcome=%v err=%v", outcome, err)
	}

	// hashA opnieuw aanbieden is nu hergebruik (buiten het respijt: grace 0).
	newHashA2 := auth.HashOpaque("toestel-a-rotatie-2")
	outcome, _, _, err = store.RotateRefreshToken(ctx, hashA, newHashA2, now.Add(3*time.Hour), now.Add(2*time.Minute), 0)
	if err != nil {
		t.Fatal(err)
	}
	if outcome != auth.RefreshReused {
		t.Fatalf("hergebruik van keten A gaf %v, verwacht RefreshReused", outcome)
	}

	// Keten B roteert nog gewoon: de intrekking van A's keten raakte B niet.
	newHashB1 := auth.HashOpaque("toestel-b-rotatie-1")
	outcome, _, _, err = store.RotateRefreshToken(ctx, hashB, newHashB1, now.Add(2*time.Hour), now.Add(time.Minute), 0)
	if err != nil || outcome != auth.RefreshOK {
		t.Fatalf("keten B hoort ongemoeid te werken: outcome=%v err=%v", outcome, err)
	}
}
