package mcp

import (
	"encoding/json"
	"maps"
	"slices"
	"strings"
	"testing"
)

// schemaNode is het deel van JSON Schema dat gen_mcp_tools.py schrijft en waar
// deze toets naar kijkt.
type schemaNode struct {
	Ref        string                 `json:"$ref"`
	Type       any                    `json:"type"` // een naam, of een lijst met "null" erbij
	Format     string                 `json:"format"`
	Enum       []any                  `json:"enum"`
	Properties map[string]*schemaNode `json:"properties"`
	Items      *schemaNode            `json:"items"`
	Required   []string               `json:"required"`
	Defs       map[string]*schemaNode `json:"$defs"`
	OneOf      []*schemaNode          `json:"oneOf"`
	AnyOf      []*schemaNode          `json:"anyOf"`
	AllOf      []*schemaNode          `json:"allOf"`
}

const idRef = "#/$defs/Id"

// freeText verzamelt elk veld waar een tool vrije tekst in aanneemt: een string
// die geen Id en geen enum is.
func freeText(root, n *schemaNode, path string, out map[string]bool) {
	if n == nil || n.Ref == idRef || len(n.Enum) > 0 || n.Format == "uuid" {
		return
	}
	if n.Ref != "" {
		freeText(root, root.Defs[strings.TrimPrefix(n.Ref, "#/$defs/")], path, out)
		return
	}
	names, _ := n.Type.([]any)
	if n.Type == "string" || slices.Contains(names, any("string")) {
		out[path] = true
	}
	for name, child := range n.Properties {
		freeText(root, child, path+"."+name, out)
	}
	freeText(root, n.Items, path+"[]", out)
	for _, group := range [][]*schemaNode{n.OneOf, n.AnyOf, n.AllOf} {
		for _, child := range group {
			freeText(root, child, path, out)
		}
	}
}

// allowedFreeText is wat een destructieve tool aan vrije tekst mag aannemen, met
// de reden. Geen van deze velden wijst aan wat er geraakt wordt; dat doet alleen
// een id in het pad.
var allowedFreeText = map[string]string{
	"args.idempotency_key":                  "sleutel van de aanvraag",
	"deleteLibrary.body.confirm":            "bevestiging naast library_id",
	"restoreBackup.body.confirm":            "bevestiging naast backup_id",
	"updateUser.body.password":              "nieuwe waarde; G1 weigert hem voor een token",
	"replaceMemory.body.facts[].value":      "de nieuwe inhoud van het eigen geheugen",
	"patchSettings.body.server_name":        "nieuwe waarde",
	"patchSettings.body.access_token_ttl":   "nieuwe waarde",
	"patchSettings.body.refresh_token_ttl":  "nieuwe waarde",
	"patchSettings.body.stream_token_ttl":   "nieuwe waarde",
	"patchSettings.body.stream_session_ttl": "nieuwe waarde",
	"patchSettings.body.public_url":         "nieuwe waarde",
	"patchSettings.body.web_origin":         "nieuwe waarde",
	"patchSettings.body.cors_origins[]":     "nieuwe waarde",
}

// K rij 21: een titel uit de bibliotheek is nooit het argument waarmee een
// destructieve tool zijn doel kiest. Het register komt uit het contract, dus een
// nieuwe operatie met een vrij tekstveld faalt hier tot iemand de reden opschrijft.
func TestDestructiveToolsSelectTheirTargetByIDOnly(t *testing.T) {
	seen := map[string]bool{}
	checked := 0
	for _, op := range Operations() {
		var schema schemaNode
		if err := json.Unmarshal(op.InputSchema, &schema); err != nil {
			t.Fatal(err)
		}

		// Voor elke tool die iets kan veranderen: elk padsegment is verplicht en
		// een Id of een vaste keuze.
		if op.Kind == KindPrepare && strings.Contains(op.Path, "{") {
			path := schema.Properties["path"]
			if path == nil || !slices.Contains(schema.Required, "path") {
				t.Errorf("%s: het doel in %s is niet verplicht", op.Name, op.Path)
				continue
			}
			for name, node := range path.Properties {
				if !slices.Contains(path.Required, name) {
					t.Errorf("%s: padargument %s is niet verplicht", op.Name, name)
				}
				loose := map[string]bool{}
				if freeText(&schema, node, "", loose); len(loose) > 0 {
					t.Errorf("%s: padargument %s is vrije tekst en geen Id", op.Name, name)
				}
			}
		}
		if !op.Destructive {
			continue
		}
		checked++
		found := map[string]bool{}
		freeText(&schema, &schema, "", found)
		for field := range found {
			key := op.Name + field
			if field == ".idempotency_key" {
				key = "args.idempotency_key"
			}
			seen[key] = true
			if allowedFreeText[key] == "" {
				t.Errorf("%s neemt vrije tekst aan in %s; een destructieve tool kiest zijn doel met een id", op.Name, strings.TrimPrefix(field, "."))
			}
		}
	}
	if checked < 10 {
		t.Fatalf("maar %d destructieve tools in het register", checked)
	}
	for _, key := range slices.Sorted(maps.Keys(allowedFreeText)) {
		if !seen[key] {
			t.Errorf("%s staat in de lijst maar niet meer in het register", key)
		}
	}
}
