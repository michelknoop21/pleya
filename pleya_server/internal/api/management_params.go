package api

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"sync"

	"github.com/google/jsonschema-go/jsonschema"

	"github.com/edde746/plezy/pleya_server/internal/id"
	tools "github.com/edde746/plezy/pleya_server/internal/mcp"
)

// De toets van params tegen het schema van de route (contractvoorstel
// hoofdstuk 5: "gevalideerd tegen dat schema"). Zonder deze toets komt een veld
// dat de route niet kent als "wat er verandert" in de preview, terwijl het
// uitvoeren het negeert: een mens keurt dan iets goed wat niet bestaat.
//
// De bron is het toolregister in internal/mcp, dat scripts/gen_mcp_tools.py uit
// openapi.yaml afleidt. CI houdt dat gelijk met --check, dus hier staat geen
// tweede lijst van velden. TestG1RoutesReadWhatTheSchemaAllows houdt het schema
// daarnaast gelijk aan wat de handlers werkelijk lezen.

var errParamsDoNotFit = errors.New("params passen niet op het schema van de route")

// paramSchemas geeft per capability het schema van {path, query, body}.
var paramSchemas = sync.OnceValue(func() map[string]*jsonschema.Resolved {
	out := map[string]*jsonschema.Resolved{}
	for _, operation := range tools.Operations() {
		if operation.Kind != tools.KindPrepare {
			continue
		}
		resolved, err := paramSchema(operation.InputSchema)
		if err != nil {
			// Het register is ingebed; een onleesbaar schema is een bouwfout.
			panic(fmt.Sprintf("schema van %s: %v", operation.Name, err))
		}
		out[operation.Name] = resolved
	}
	return out
})

// paramSchema maakt van het invoerschema van een voorbereidtool het schema van
// params: alleen path, query en body, en elk object gesloten.
func paramSchema(raw json.RawMessage) (*jsonschema.Resolved, error) {
	var root map[string]any
	if err := json.Unmarshal(raw, &root); err != nil {
		return nil, err
	}
	properties := map[string]any{}
	required := []any{}
	given, _ := root["properties"].(map[string]any)
	needed, _ := root["required"].([]any)
	for _, part := range []string{"path", "query", "body"} {
		schema, ok := given[part]
		if !ok {
			continue
		}
		properties[part] = schema
		for _, name := range needed {
			if name == part {
				required = append(required, name)
			}
		}
	}
	params := map[string]any{"type": "object", "properties": properties, "required": required}
	if defs, ok := root["$defs"]; ok {
		params["$defs"] = defs
	}
	closeObjects(params)
	closed, err := json.Marshal(params)
	if err != nil {
		return nil, err
	}
	var schema jsonschema.Schema
	if err := json.Unmarshal(closed, &schema); err != nil {
		return nil, err
	}
	return schema.Resolve(nil)
}

// closeObjects zet additionalProperties op false bij elk object dat zijn velden
// noemt maar niet gesloten is (CreateDownloadRequest, LibraryPermission). De
// handlers weigeren daar een onbekend veld ook (decodeBody).
func closeObjects(schema map[string]any) {
	for _, group := range []string{"properties", "$defs"} {
		if children, ok := schema[group].(map[string]any); ok {
			for _, child := range children {
				if s, ok := child.(map[string]any); ok {
					closeObjects(s)
				}
			}
		}
	}
	for _, key := range []string{"items", "additionalProperties"} {
		if s, ok := schema[key].(map[string]any); ok {
			closeObjects(s)
		}
	}
	for _, key := range []string{"anyOf", "oneOf", "allOf"} {
		if list, ok := schema[key].([]any); ok {
			for _, child := range list {
				if s, ok := child.(map[string]any); ok {
					closeObjects(s)
				}
			}
		}
	}
	if _, named := schema["properties"]; named {
		if _, set := schema["additionalProperties"]; !set {
			schema["additionalProperties"] = false
		}
	}
}

// idShape zegt waar in params een id staat, volgens het contracttype Id.
type idShape struct {
	isID   bool
	fields map[string]*idShape
	items  *idShape
}

// idShapes komt uit hetzelfde register als paramSchemas, zodat een nieuw id-veld
// niet ook hier genoemd hoeft te worden.
var idShapes = sync.OnceValue(func() map[string]*idShape {
	out := map[string]*idShape{}
	for _, operation := range tools.Operations() {
		var root map[string]any
		if operation.Kind != tools.KindPrepare {
			continue
		}
		if err := json.Unmarshal(operation.InputSchema, &root); err != nil {
			panic(fmt.Sprintf("schema van %s: %v", operation.Name, err))
		}
		defs, _ := root["$defs"].(map[string]any)
		out[operation.Name] = shapeOf(root, defs)
	}
	return out
})

func shapeOf(schema, defs map[string]any) *idShape {
	if ref, ok := schema["$ref"].(string); ok {
		name := strings.TrimPrefix(ref, "#/$defs/")
		if name == "Id" {
			return &idShape{isID: true}
		}
		target, _ := defs[name].(map[string]any)
		return shapeOf(target, defs)
	}
	shape := &idShape{fields: map[string]*idShape{}}
	properties, _ := schema["properties"].(map[string]any)
	for name, child := range properties {
		if child, ok := child.(map[string]any); ok {
			shape.fields[name] = shapeOf(child, defs)
		}
	}
	if items, ok := schema["items"].(map[string]any); ok {
		shape.items = shapeOf(items, defs)
	}
	return shape
}

// canonical schrijft elk id in value in de vorm die de server zelf geeft. Een
// waarde die geen id is blijft staan; de route wijst haar af.
func (s *idShape) canonical(value any) any {
	switch v := value.(type) {
	case string:
		if s.isID {
			if parsed, err := id.Parse(v); err == nil {
				return parsed.String()
			}
		}
	case map[string]any:
		for name, child := range v {
			if shape := s.fields[name]; shape != nil {
				v[name] = shape.canonical(child)
			}
		}
	case []any:
		if s.items != nil {
			for i, child := range v {
				v[i] = s.items.canonical(child)
			}
		}
	}
	return value
}

// canonicalIDs is de enige plek die id's in params normaliseert, vóór
// klassering, preview, hash en opslag. Een id in hoofdletters wijst dezelfde
// bibliotheek aan, maar zou anders zonder naam naast zijn recht staan.
func canonicalIDs(c capability, p opParams) (opParams, error) {
	raw, _, err := canonicalParams(p)
	if err != nil {
		return p, err
	}
	var value any
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.UseNumber()
	if err := dec.Decode(&value); err != nil {
		return p, err
	}
	shape := idShapes()[c.name]
	if shape == nil {
		return p, errParamsDoNotFit
	}
	out, err := json.Marshal(shape.canonical(value))
	if err != nil {
		return p, err
	}
	return decodeParams(out)
}

// checkParams toetst p tegen het schema van de route van c. Een capability
// zonder schema weigert alles.
func checkParams(c capability, p opParams) error {
	schema, ok := paramSchemas()[c.name]
	if !ok {
		return errParamsDoNotFit
	}
	canonical, _, err := canonicalParams(p)
	if err != nil {
		return err
	}
	// Alleen om te toetsen: jsonschema kent json.Number niet als getal. Wat
	// opgeslagen en uitgevoerd wordt blijft de canonieke vorm.
	var instance any
	if err := json.Unmarshal(canonical, &instance); err != nil {
		return err
	}
	if err := schema.Validate(instance); err != nil {
		return fmt.Errorf("%w: %v", errParamsDoNotFit, err)
	}
	return nil
}
