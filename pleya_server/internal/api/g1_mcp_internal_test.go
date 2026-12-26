package api

import (
	"net/http/httptest"
	"testing"

	tools "github.com/edde746/plezy/pleya_server/internal/mcp"
)

// Negatieve controle 1 en 2 op de tweede grens: welke route een tool via /mcp
// ook probeert, alleen lezen, voorbereiden, uitvoeren en annuleren komen door.
func TestG1MCPRouteBoundary(t *testing.T) {
	read := tools.Operation{Name: "listLibraries", Method: "GET", Path: "/libraries", Kind: tools.KindRead}
	prepare := tools.Operation{Name: "deleteLibrary", Method: "DELETE", Path: "/libraries/{library_id}", Kind: tools.KindPrepare, Classes: []string{"c"}}
	execute := tools.Operation{Name: "executeOperation", Method: "POST", Path: "/management/operations/{operation_id}/execute", Kind: tools.KindControl}
	cancel := tools.Operation{Name: "cancelOperation", Method: "POST", Path: "/management/operations/{operation_id}/cancel", Kind: tools.KindControl}
	unknown := tools.Operation{Name: "deleteLibrary", Method: "DELETE", Path: "/libraries/{library_id}"}
	for _, tc := range []struct {
		name         string
		operation    tools.Operation
		method, path string
		allowed      bool
	}{
		{"lezen", read, "GET", "/pleya/v1/libraries", true},
		{"lezen muteert niet", read, "POST", "/pleya/v1/libraries", false},
		{"voorbereiden", prepare, "POST", tools.OperationsPath, true},
		{"voorbereidtool op de oude route", prepare, "DELETE", "/pleya/v1/libraries/lib1", false},
		{"voorbereidtool op een andere route", prepare, "POST", tools.OperationsPath + "/op1/approve", false},
		{"uitvoeren", execute, "POST", tools.OperationsPath + "/op1/execute", true},
		{"annuleren", cancel, "POST", tools.OperationsPath + "/op1/cancel", true},
		{"uitvoeren als annuleren", execute, "POST", tools.OperationsPath + "/op1/cancel", false},
		{"goedkeuren", execute, "POST", tools.OperationsPath + "/op1/approve", false},
		{"opties", execute, "POST", tools.OperationsPath + "/op1/approve/options", false},
		{"diepere route", execute, "POST", tools.OperationsPath + "/op1/x/execute", false},
		{"zonder soort", unknown, "DELETE", "/pleya/v1/libraries/lib1", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			r := httptest.NewRequest(tc.method, "http://fixture"+tc.path, nil)
			if got := mcpRouteAllowed(tc.operation, r); got != tc.allowed {
				t.Fatalf("%s %s via %s: %v", tc.method, tc.path, tc.operation.Name, got)
			}
		})
	}
}
