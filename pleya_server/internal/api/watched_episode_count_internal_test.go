package api

import (
	"io"
	"log/slog"
	"net/http/httptest"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
	"github.com/edde746/plezy/pleya_server/internal/id"
)

// TestFailedWatchedEpisodeCountStaysNull: nul zou beweren dat er niets gekeken
// is, en dat weet de server hier niet. Een gesloten pool faalt zonder database.
func TestFailedWatchedEpisodeCountStaysNull(t *testing.T) {
	pool, err := pgxpool.New(t.Context(), "postgres://niemand@127.0.0.1:1/geen")
	if err != nil {
		t.Fatal(err)
	}
	pool.Close()
	s := &Server{log: slog.New(slog.NewTextHandler(io.Discard, nil)), opts: Options{Catalog: catalog.NewStore(pool)}}
	items := []Item{{ID: id.New().String(), Kind: "show"}}
	s.hydrateWatchedEpisodes(httptest.NewRequest("GET", "/", nil), items, id.New())
	if got := items[0].WatchedEpisodeCount; got != nil {
		t.Fatalf("na een mislukte telling staat er %d, wil null", *got)
	}
}
