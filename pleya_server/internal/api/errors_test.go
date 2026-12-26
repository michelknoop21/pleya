package api

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"syscall"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/database"
)

// TestErrorRegisterMatchesTheSpecification houdt de tabel gelijk aan hoofdstuk
// 7.1 van de specificatie.
//
// De code is het contract en de status draagt de grofmazige categorie; lopen die
// twee uiteen, dan leest een client iets anders uit het een dan uit het ander.
func TestErrorRegisterMatchesTheSpecification(t *testing.T) {
	want := map[string]struct {
		status    int
		retryable bool
	}{
		"library.artwork_invalid":            {400, false},
		"library.artwork_stale":              {409, false},
		"library.artwork_source_unavailable": {503, true},
		"library.artwork_source_changed":     {409, false},
		"library.artwork_image_invalid":      {502, false},
		"auth.invalid_credentials":           {401, false},
		"auth.token_expired":                 {401, false},
		"auth.token_invalid":                 {401, false},
		"auth.refresh_token_reused":          {401, false},
		"auth.setup_required":                {409, false},
		"auth.setup_already_completed":       {409, false},
		"auth.setup_code_invalid":            {401, false},
		"auth.rate_limited":                  {429, true},
		"auth.user_not_found":                {404, false},
		"auth.username_taken":                {409, false},
		"auth.owner_immutable":               {409, false},
		"auth.session_not_found":             {404, false},
		"auth.permission_not_allowed":        {409, false},
		"auth.scope_exceeds_role":            {400, false},
		"auth.scope_insufficient":            {403, false},
		"auth.origin_rejected":               {403, false},
		"auth.device_key_invalid":            {400, false},
		"library.not_found":                  {404, false},
		"library.scan_in_progress":           {409, true},
		"library.cursor_invalid":             {400, false},
		"library.search_query_empty":         {400, false},
		"library.version_multifile":          {409, false},
		"playback.version_unavailable":       {409, true},
		"playback.range_not_satisfiable":     {416, false},
		"playback.not_playable":              {415, false},
		"playback.transcode_busy":            {503, true},
		"library.download_not_permitted":     {403, false},
		"library.delete_not_permitted":       {403, false},
		"library.media_delete_unavailable":   {409, false},
		"library.media_delete_incomplete":    {409, false},
		"library.download_not_ready":         {409, true},
		"library.download_changed":           {409, false},
		"playback.transcode_failed":          {502, false},
		"library.personal_invalid":           {400, false},
		"library.list_invalid":               {400, false},
		"library.list_not_owner":             {403, false},
		"library.list_share_not_permitted":   {403, false},
		"library.list_conflict":              {409, false},
		"memory.invalid":                     {400, false},
		"memory.not_permitted":               {403, false},
		"memory.too_large":                   {413, false},
		"memory.conflict":                    {409, false},
		"memory.epoch_changed":               {409, false},
		"memory.deleted":                     {409, false},
		"memory.limit_reached":               {409, false},
		"memory.duplicate":                   {409, false},
		"storage.unavailable":                {503, true},
		"storage.full":                       {507, false},
		"session.invalid":                    {400, false},
		"settings.invalid_value":             {400, false},
		"session.stream_session_limit":       {429, false},
		"server.internal":                    {500, false},
		"server.confirm_mismatch":            {409, false},
		"library.slug_taken":                 {409, false},
		"library.not_empty":                  {409, false},
		"library.config_managed":             {409, false},
		"library.not_config_managed":         {409, false},
		"library.confirm_mismatch":           {409, false},
		"storage.root_not_offered":           {400, false},
		"job.not_cancellable":                {409, false},
		"library.invalid_metadata_query":     {400, false},
		"library.metadata_unavailable":       {503, true},
		"library.metadata_failed":            {502, true},
		"library.invalid_match":              {400, false},
		"library.filter_invalid":             {400, false},
		"server.maintenance":                 {503, true},
		"server.database_unavailable":        {503, true},
		"server.backup_busy":                 {409, true},
		"server.backup_not_restorable":       {409, false},
		"playback.file_corrupt":              {422, false},
		"playback.selection_invalid":         {400, false},
		// G1 (contractvoorstel hoofdstuk 7): het domein operation en de
		// laatste beheerder.
		"auth.last_admin":                      {409, false},
		"operation.not_found":                  {404, false},
		"operation.expired":                    {409, false},
		"operation.revision_mismatch":          {409, false},
		"operation.not_approved":               {409, false},
		"operation.approval_channel_forbidden": {403, false},
		"operation.approval_required":          {403, false},
		"operation.secure_context_required":    {409, false},
		"operation.passkey_required":           {403, false},
		"operation.permission_revoked":         {403, false},
		"operation.already_finished":           {409, false},
		// Fixronde review A M2: dubbel credential-id bij registreren.
		"operation.passkey_already_registered": {409, false},
	}

	want[CodeInvalidOverride] = struct {
		status    int
		retryable bool
	}{400, false}
	want[CodeOverrideFallback] = struct {
		status    int
		retryable bool
	}{409, true}

	// Deze tabel spiegelt hoofdstuk 7.1 voor zover deze server hem draait.
	// settings.invalid_value kwam erbij met S1.2, server.confirm_mismatch met
	// S1.3, auth.permission_not_allowed met S1.4, auth.scope_exceeds_role met
	// S1.5, auth.origin_rejected met S1.8 en de vier bibliotheekcodes met S2.2, job.not_cancellable met S2.4 (het achtste domein), library.not_config_managed met S2.5, de vijf codes van venster 7 met S25,
	// elk samen met het endpoint dat hem stuurt: een code in het register
	// zonder handler zou hier groen staan en in het contract een belofte zijn
	// die niemand nakomt.

	for code, expect := range want {
		entry, ok := errorTable[code]
		if !ok {
			t.Errorf("%s staat niet in het register", code)
			continue
		}
		if entry.status != expect.status {
			t.Errorf("%s geeft %d, de specificatie zegt %d", code, entry.status, expect.status)
		}
		if entry.retryable != expect.retryable {
			t.Errorf("%s heeft retryable=%v, de specificatie zegt %v", code, entry.retryable, expect.retryable)
		}
	}
	for code := range errorTable {
		if _, ok := want[code]; !ok {
			t.Errorf("%s staat in het register maar niet in de specificatie", code)
		}
	}
}

// TestWriteInternalAnswersServerInternal legt vast welk domein een onvoorziene
// fout in deze server krijgt.
//
// Tot venster 1 was dat storage.unavailable, omdat het register niets beters
// had. Sinds DEC-136 heeft het server.internal, en dan is opslag noemen bij een
// fout die niets met opslag te maken heeft een onwaar antwoord.
func TestWriteInternalAnswersServerInternal(t *testing.T) {
	rec := httptest.NewRecorder()
	writeInternal(rec, nil, errors.New("een fout die de handler niet had voorzien"))

	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("status = %d, wil 500", rec.Code)
	}
	var body errorEnvelope
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("antwoord is geen envelop: %v", err)
	}
	if body.Error.Code != CodeInternal {
		t.Fatalf("code = %q, wil %q", body.Error.Code, CodeInternal)
	}
	if body.Error.Retryable {
		t.Fatal("retryable = true; een deterministische fout opnieuw laten proberen levert dezelfde fout op")
	}
	if body.Error.Message != "internal error" {
		t.Fatalf("message = %q; de oorzaak hoort in het log en niet op de lijn", body.Error.Message)
	}
}

// TestStorageUnavailableKeepsItsOwnMeaning is de andere helft van hetzelfde
// onderscheid: de code blijft bestaan, met zijn eigen status en retryable, voor
// opslag die werkelijk weg is.
//
// Zonder deze helft zou een repareerpoging die storage.unavailable gewoon op
// 500 zet ook groen zijn, en dan was het onderscheid alsnog verdwenen.
func TestStorageUnavailableKeepsItsOwnMeaning(t *testing.T) {
	rec := httptest.NewRecorder()
	writeError(rec, nil, CodeStorageUnavailable, "opslag niet bereikbaar", nil)

	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("status = %d, wil 503", rec.Code)
	}
	var body errorEnvelope
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatalf("antwoord is geen envelop: %v", err)
	}
	if body.Error.Code != CodeStorageUnavailable {
		t.Fatalf("code = %q, wil %q", body.Error.Code, CodeStorageUnavailable)
	}
	if !body.Error.Retryable {
		t.Fatal("retryable = false; opslag die weg is kan terugkomen, en dan is opnieuw proberen juist wel zinvol")
	}
}

// TestWriteInternalNamesTheTwoFailurePaths: een volle schijf en een weggevallen
// database zijn geen fout van de handler en krijgen hun eigen code (S25.5),
// ook op een pad dat er zelf niet aan dacht. De echte oorzaken staan in de
// settest in failure_paths_test.go; dit is de vertaling zelf.
func TestWriteInternalNamesTheTwoFailurePaths(t *testing.T) {
	for _, tc := range []struct {
		err    error
		code   string
		status int
	}{
		{&os.PathError{Op: "write", Path: "/config/token-signing.key.tmp", Err: syscall.ENOSPC}, CodeStorageFull, 507},
		{fmt.Errorf("query: %w", database.ErrUnavailable), CodeDatabaseUnavailable, 503},
		{errors.New("iets anders"), CodeInternal, 500},
	} {
		rec := httptest.NewRecorder()
		writeInternal(rec, nil, tc.err)
		var body errorEnvelope
		_ = json.Unmarshal(rec.Body.Bytes(), &body)
		if rec.Code != tc.status || body.Error.Code != tc.code {
			t.Errorf("%v gaf %d %s, verwacht %d %s", tc.err, rec.Code, body.Error.Code, tc.status, tc.code)
		}
	}
}
