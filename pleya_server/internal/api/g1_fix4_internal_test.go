package api

import (
	"context"
	"testing"

	"github.com/edde746/plezy/pleya_server/internal/auth"
	"github.com/edde746/plezy/pleya_server/internal/id"
	"github.com/edde746/plezy/pleya_server/internal/operations"
)

// S1: resourceReadable is fail-closed. Elk bekend type heeft een eigen regel,
// en een onbekend type is voor niemand leesbaar, ook niet voor een beheerder.
func TestG1ResourceReadableIsFailClosed(t *testing.T) {
	s := &Server{}
	ctx := context.Background()
	member := actor{userID: id.New(), role: auth.RoleMember}
	admin := actor{userID: id.New(), role: auth.RoleAdmin}
	op := operations.Operation{ActorUserID: member.userID}
	cases := []struct {
		kind, rid string
		reader    actor
		want      bool
	}{
		{"onbekend", "x", admin, false},
		{"", "x", admin, false},
		{"job", id.New().String(), member, false},
		{"job", id.New().String(), admin, true},
		{"backup", id.New().String(), member, false},
		{"backup", id.New().String(), admin, true},
		{"settings", "", member, false},
		{"settings", "", admin, true},
		{"history", member.userID.String(), member, true},
		{"history", member.userID.String(), admin, false},
		{"user", member.userID.String(), member, true},
		{"user", admin.userID.String(), member, false},
		// Zonder opslag is een sessie voor niemand leesbaar.
		{"session", id.New().String(), admin, false},
		{"session", id.New().String(), member, false},
	}
	for _, tc := range cases {
		got, err := s.resourceReadable(ctx, tc.reader, op, PreviewResourceWire{Kind: tc.kind, ID: tc.rid})
		if err != nil || got != tc.want {
			t.Errorf("%s voor %s: %v %v, verwacht %v", tc.kind, tc.reader.role, got, err, tc.want)
		}
	}
	// Admin met een token zonder beheerbereik leest geen beheerdata.
	readToken := actor{userID: id.New(), role: auth.RoleAdmin, viaAPIToken: true, scope: auth.APIScopeRead}
	if ok, _ := s.resourceReadable(ctx, readToken, op, PreviewResourceWire{Kind: "job", ID: id.New().String()}); ok {
		t.Error("job leesbaar voor een leestoken van een beheerder")
	}
}

// S2: de grens op getallen in params (contract §5).
func TestG1NumberLengthLimit(t *testing.T) {
	refused := []string{"1e131000", "-1e131000", "1E400", "1e+41", "1e-41", "1e99999999999999999999",
		"0.00000000000000000000000000000000000000001", "12345678901234567890123456789012345678901"}
	for _, lit := range refused {
		if !numberTooLong(lit) {
			t.Errorf("%s hoort geweigerd te worden", lit)
		}
	}
	for _, lit := range []string{"0", "-0", "1e3", "9007199254740993", "-12.5", "1e36", "1E-30", "1234567890123456789012345678901234567890"} {
		if numberTooLong(lit) {
			t.Errorf("%s hoort te mogen", lit)
		}
	}
	if !paramsHaveLongNumber([]byte(`{"body":{"a":[1,{"b":1e400}]}}`)) || paramsHaveLongNumber([]byte(`{"body":{"a":"1e400"}}`)) {
		t.Error("paramsHaveLongNumber leest de tokens verkeerd")
	}
}
