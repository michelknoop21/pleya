package api_test

import (
	"context"
	"errors"
	"net/http"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/api"
	mgmtops "github.com/edde746/plezy/pleya_server/internal/operations"
)

// Regressietests bij review B van PR #738 (G1): revisiecontrole en verbruik
// in één transactie, en eerlijke uitkomsten na een storing.

// Review M1: een wijziging van de resource die vastligt vlak voor het verbruik
// van het akkoord ziet de server, omdat de revisie in dezelfde transactie als
// de CAS opnieuw uitgerekend wordt. De operation blijft approved.
func TestG1RevisionIsCheckedInsideTheExecuteTransaction(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	lib := e.libs[0].ID
	op := e.prepareOp("refreshLibraryMetadata", map[string]any{"path": map[string]any{"library_id": lib.String()}}, opKey("m1"), agent)
	e.approveOp(op, http.StatusOK)

	fired := false
	e.server.SetExecuteHooks(func() {
		if fired {
			return
		}
		fired = true
		if _, err := e.pool.Exec(context.Background(), `UPDATE libraries SET title = 'Tussendoor', updated_at = now() WHERE id = $1`, lib); err != nil {
			t.Error(err)
		}
	}, nil)
	late := e.executeOp(op, http.StatusConflict, agent)
	if errorCode(t, late) != "operation.revision_mismatch" {
		t.Fatalf("wijziging vlak voor het verbruik: %s", late.Body.String())
	}
	if !fired {
		t.Fatal("haak draaide niet")
	}
	rec := e.do(http.MethodGet, operationsPath+"/"+op.ID, nil, agent)
	if got := decodeOp(t, rec); got.State != "approved" {
		t.Errorf("toestand na weigering %q, verwacht approved", got.State)
	}
}

// Review M2: een 5xx of een verlopen context na het begin van de wijziging is
// unknown; een 4xx is een weigering vóór de wijziging en blijft failed.
func TestG1FailedRouteStateIsUnknownAfterAServerError(t *testing.T) {
	cases := []struct {
		status int
		ctxErr error
		want   string
	}{
		{http.StatusBadRequest, nil, mgmtops.StateFailed},
		{http.StatusForbidden, nil, mgmtops.StateFailed},
		{http.StatusConflict, nil, mgmtops.StateFailed},
		{http.StatusInternalServerError, nil, mgmtops.StateUnknown},
		{http.StatusServiceUnavailable, nil, mgmtops.StateUnknown},
		{http.StatusBadRequest, context.DeadlineExceeded, mgmtops.StateUnknown},
	}
	for _, c := range cases {
		if got := api.FailedRouteState(c.status, c.ctxErr); got != c.want {
			t.Errorf("status %d, ctx %v: %q, verwacht %q", c.status, c.ctxErr, got, c.want)
		}
	}
}

// Review M3: lukt het vastleggen van de uitkomst niet, dan probeert de server
// het opnieuw en valt hij terug op unknown, in plaats van de operation op
// executing te laten staan.
func TestG1FinishFailureFallsBackToUnknown(t *testing.T) {
	e := newEnv(t)
	e.setup(e.putSetupCode())
	admin := e.createToken(map[string]any{"name": "Beheeragent", "scope": "admin"}, http.StatusCreated)
	agent := asToken(admin.Secret)

	op := e.prepareOp("createLibrary", libraryParams("Storing"), opKey("m3"), agent)
	e.approveOp(op, http.StatusOK)
	attempts := 0
	e.server.SetExecuteHooks(nil, func(state string) error {
		if state == mgmtops.StateUnknown {
			return nil
		}
		attempts++
		return errors.New("database even weg")
	})
	got := decodeOp(t, e.executeOp(op, http.StatusOK, agent))
	if got.State != "unknown" {
		t.Fatalf("toestand %q, verwacht unknown", got.State)
	}
	if attempts < 2 {
		t.Errorf("%d pogingen, verwacht een herhaling", attempts)
	}
}
