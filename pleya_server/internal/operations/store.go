// Package operations bewaart de voorbereide beheerhandelingen van G1 (Roadmap
// C-05/S16) en hun akkoorden.
//
// Een agent met een API-token voert een beheer- of zware actie niet rechtstreeks
// uit. Hij bereidt een operation voor; de server maakt de preview en legt de
// revisie vast; een mens keurt goed in Pleya Web; daarna voert de voorbereider
// precies één keer uit. Het contract staat in
// docs/pleya-server-mcp-g1-contract-proposal.md, de tabellen in migratie 0039.
//
// Dit pakket kent alleen de toestanden en hun overgangen. Welke route een
// capability is, wie wat mag en wat de preview zegt, staat in internal/api: dat
// is autorisatie op het aanvraagpad, en die hoort bij de handlers.
package operations

import (
	"context"
	"errors"
	"fmt"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/id"
)

// ErrNotFound betekent dat de gevraagde rij niet bestaat.
var ErrNotFound = errors.New("niet gevonden")

// Store is de opslag van operations en akkoorden.
type Store struct {
	pool *pgxpool.Pool
}

// NewStore maakt een store op pool.
func NewStore(pool *pgxpool.Pool) *Store { return &Store{pool: pool} }

// CollectionOwner geeft de eigenaar van een collectie. De gate gebruikt hem om
// "de collectie van een ander beheren" van een eigen wijziging te onderscheiden
// (contractvoorstel hoofdstuk 9).
func (s *Store) CollectionOwner(ctx context.Context, collectionID id.ID) (id.ID, error) {
	var owner id.ID
	err := s.pool.QueryRow(ctx, `SELECT owner_id FROM collections WHERE id = $1`, collectionID).Scan(&owner)
	if errors.Is(err, pgx.ErrNoRows) {
		return id.Nil, ErrNotFound
	}
	if err != nil {
		return id.Nil, fmt.Errorf("eigenaar van collectie lezen: %w", err)
	}
	return owner, nil
}
