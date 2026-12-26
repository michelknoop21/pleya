package api

import (
	"encoding/json"
	"os"
	"slices"
	"strings"
	"testing"

	tools "github.com/edde746/plezy/pleya_server/internal/mcp"
)

// De capabilitytabel in Go en mcp_policy.json beschrijven dezelfde indeling:
// elke capability is in de policy een voorbereidtool met dezelfde klassen,
// dezelfde methode en hetzelfde pad, en elke voorbereidtool is een capability.
func TestCapabilityTableMatchesTheMCPPolicy(t *testing.T) {
	raw, err := os.ReadFile("../../scripts/mcp_policy.json")
	if err != nil {
		t.Fatal(err)
	}
	var policy map[string]struct {
		Access  string   `json:"access"`
		Method  string   `json:"method"`
		Path    string   `json:"path"`
		Classes []string `json:"classes"`
	}
	if err := json.Unmarshal(raw, &policy); err != nil {
		t.Fatal(err)
	}
	seen := map[string]bool{}
	for _, c := range capabilities {
		seen[c.name] = true
		rule, ok := policy[c.name]
		if !ok || rule.Access != "prepare" {
			t.Errorf("%s: geen voorbereidtool in de policy", c.name)
			continue
		}
		classes := make([]string, 0, len(c.classes))
		for _, class := range c.classes {
			classes = append(classes, string(class))
		}
		if !slices.Equal(classes, rule.Classes) {
			t.Errorf("%s: klassen %v in Go, %v in de policy", c.name, classes, rule.Classes)
		}
		if !strings.EqualFold(c.method, rule.Method) || "/pleya/v1"+rule.Path != c.path && rule.Path != c.path {
			t.Errorf("%s: %s %s in Go, %s %s in de policy", c.name, c.method, c.path, rule.Method, rule.Path)
		}
	}
	for name, rule := range policy {
		if rule.Access == "prepare" && !seen[name] {
			t.Errorf("%s: voorbereidtool zonder capability", name)
		}
	}
	// Het gegenereerde register volgt de policy.
	for _, operation := range tools.Operations() {
		if operation.Kind == tools.KindPrepare && !seen[operation.Name] {
			t.Errorf("%s: voorbereidtool in het register zonder capability", operation.Name)
		}
	}
}
