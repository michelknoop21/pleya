package api

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"

	"github.com/jackc/pgx/v5"

	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/operations"
)

// errPasskeyUnavailable: er is (nog) geen passkey die dit akkoord kan geven.
var errPasskeyUnavailable = errors.New("geen passkey beschikbaar")

func (s *Server) beginPasskeyApproval(_ context.Context, _ actor, _ operations.Operation) (any, error) {
	return nil, errPasskeyUnavailable
}

func (s *Server) verifyPasskeyApproval(_ context.Context, _ actor, _ operations.Operation, _ json.RawMessage) (id.ID, func(pgx.Tx) error, error) {
	return id.Nil, nil, errPasskeyUnavailable
}

func (s *Server) isPasskeyError(err error) bool { return errors.Is(err, errPasskeyUnavailable) }

func (s *Server) writePasskeyError(w http.ResponseWriter, err error) {
	if s.isPasskeyError(err) {
		writeError(w, s.log, CodeOperationPasskeyRequired, "class c needs a valid passkey assertion", nil)
		return
	}
	writeInternal(w, s.log, err)
}
