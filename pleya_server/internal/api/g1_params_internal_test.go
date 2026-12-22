package api

import (
	"encoding/json"
	"go/ast"
	"go/parser"
	"go/token"
	"io/fs"
	"reflect"
	"slices"
	"strconv"
	"strings"
	"testing"

	tools "github.com/edde746/plezy/pleya_server/internal/mcp"
)

// bodySchema geeft de velden van de body uit het toolregister, en of er een is.
func bodySchema(t *testing.T, name string) ([]string, bool) {
	t.Helper()
	for _, operation := range tools.Operations() {
		if operation.Name != name {
			continue
		}
		var root struct {
			Properties map[string]map[string]any `json:"properties"`
			Defs       map[string]map[string]any `json:"$defs"`
		}
		if err := json.Unmarshal(operation.InputSchema, &root); err != nil {
			t.Fatal(err)
		}
		body, ok := root.Properties["body"]
		if !ok {
			return nil, false
		}
		if ref, ok := body["$ref"].(string); ok {
			body = root.Defs[strings.TrimPrefix(ref, "#/$defs/")]
		}
		var fields []string
		for field := range body["properties"].(map[string]any) {
			fields = append(fields, field)
		}
		slices.Sort(fields)
		return fields, true
	}
	t.Fatalf("%s staat niet in het register", name)
	return nil, false
}

// sampleValue maakt een waarde die op een schema past, genoeg voor deze test.
func sampleParams(t *testing.T, name string) opParams {
	t.Helper()
	c, _ := capabilityByName(name)
	p := opParams{Path: map[string]string{}}
	for _, param := range pathParamNames(c.path) {
		p.Path[param] = "0198c0de-0000-7000-8000-000000000001"
		if param == "field" {
			p.Path[param] = "title"
		}
	}
	if body, ok := sampleBodies[name]; ok {
		p.Body = json.RawMessage(body)
	}
	return p
}

const sampleID = `"0198c0de-0000-7000-8000-000000000001"`

// sampleBodies is één geldige body per route die er een leest.
var sampleBodies = map[string]string{
	"addCollectionItems": `{"item_ids":[` + sampleID + `]}`, "addPlaylistItems": `{"item_ids":[` + sampleID + `]}`,
	"replaceCollectionItems": `{"item_ids":[],"base_revision":3}`, "replacePlaylistItems": `{"item_ids":[]}`,
	"clearMemory":      `{"epoch":` + sampleID + `,"base_revision":1}`,
	"replaceMemory":    `{"epoch":` + sampleID + `,"base_revision":1,"facts":[{"id":` + sampleID + `,"category":"habit","value":"x","source":"user_explicit"}]}`,
	"createCollection": `{"title":"x","visibility":"users","shared_with":[` + sampleID + `]}`,
	"updateCollection": `{"title":"x"}`, "createPlaylist": `{"title":"x"}`, "updatePlaylist": `{"title":"x"}`,
	"createDownload":     `{"item_id":` + sampleID + `,"version_id":` + sampleID + `}`,
	"createLibrary":      `{"title":"x","kind":"movies","root_paths":["/media"],"scan_on_start":true}`,
	"updateLibrary":      `{"scan_interval_seconds":null}`,
	"deleteLibrary":      `{"confirm":"x"}`,
	"markWatchStateTree": `{"session_id":"s","explicit_action":"mark_watched"}`,
	"patchSettings":      `{"server_name":"x","max_stream_sessions":4}`, "purgeArtworkCache": `{"confirm":"purge"}`,
	"restoreBackup": `{"confirm":"x"}`, "rotateSigningKey": `{"confirm":"rotate"}`,
	"setActivitySharing":   `{"share_activity":false}`,
	"setArtworkPins":       `{"base_token":"` + strings.Repeat("a", 64) + `","poster":null}`,
	"setMetadataMatch":     `{"external_id":"603"}`,
	"setMetadataOverrides": `{"year":null,"people":[{"name":"x","role":"actor"}]}`,
	"setRating":            `{"rating":7}`, "setTrackPreference": `{"audio_language":"nl","subtitle_mode":"off"}`,
	"setUserPermissions": `{"permissions":[{"library_id":` + sampleID + `,"permission":"view"}]}`,
	"updateUser":         `{"role":"admin"}`,
}

// I1: elke capability toetst params tegen het schema van haar eigen route, ook
// de routes zonder body en zonder query.
func TestG1EveryCapabilityChecksItsParams(t *testing.T) {
	if len(capabilities) != 54 || len(paramSchemas()) != len(capabilities) {
		t.Fatalf("%d capabilities, %d schema's", len(capabilities), len(paramSchemas()))
	}
	for _, c := range capabilities {
		_, hasBody := bodySchema(t, c.name)
		if _, sampled := sampleBodies[c.name]; sampled != hasBody {
			t.Errorf("%s: schema met body %v, voorbeeld %v", c.name, hasBody, sampled)
			continue
		}
		good := sampleParams(t, c.name)
		if err := checkParams(c, good); err != nil {
			t.Errorf("%s: geldige params geweigerd: %v", c.name, err)
		}
		// Een query kent geen van deze routes.
		bad := good
		bad.Query = map[string]any{"dry_run": "true"}
		if checkParams(c, bad) == nil {
			t.Errorf("%s: query aangenomen", c.name)
		}
		// Een onbekend veld, naast de geldige velden.
		var body map[string]any
		_ = json.Unmarshal(good.Body, &body)
		if body == nil {
			body = map[string]any{}
		}
		body["verzonnen_veld"] = "ja"
		bad = good
		bad.Body, _ = json.Marshal(body)
		if checkParams(c, bad) == nil {
			t.Errorf("%s: verzonnen veld aangenomen", c.name)
		}
		if !hasBody {
			bad.Body = json.RawMessage(`{}`)
			if checkParams(c, bad) == nil {
				t.Errorf("%s: lege body aangenomen op een route zonder body", c.name)
			}
			continue
		}
		for _, wrong := range []string{`[]`, `"x"`, `7`} {
			bad.Body = json.RawMessage(wrong)
			if checkParams(c, bad) == nil {
				t.Errorf("%s: body %s aangenomen", c.name, wrong)
			}
		}
	}
	// Geneste objecten, verkeerde typen en waarden buiten het schema.
	for _, tc := range []struct{ name, body string }{
		{"setUserPermissions", `{"permissions":[{"library_id":"x","permission":"view","alleen_lezen":true}]}`},
		{"setUserPermissions", `{"permissions":[{"library_id":"x","permission":"alles"}]}`},
		{"setUserPermissions", `{"permissions":{"library_id":"x","permission":"view"}}`},
		{"replaceMemory", `{"epoch":"x","base_revision":1,"facts":[{"id":"x","category":"habit","value":"x","source":"user_explicit","tijdelijk":true}]}`},
		{"setMetadataOverrides", `{"people":[{"name":"x","role":"actor","extra":1}]}`},
		{"addPlaylistItems", `{"item_ids":["x",7]}`},
		{"addPlaylistItems", `{"item_ids":null}`},
		{"setRating", `{"rating":"7"}`},
		{"setRating", `{"rating":11}`},
		{"setActivitySharing", `{"share_activity":"nee"}`},
		{"createDownload", `{"item_id":"x","kwaliteit":"laag"}`},
		{"createPlaylist", `{}`},
	} {
		c, _ := capabilityByName(tc.name)
		p := sampleParams(t, tc.name)
		p.Body = json.RawMessage(tc.body)
		if checkParams(c, p) == nil {
			t.Errorf("%s: %s aangenomen", tc.name, tc.body)
		}
	}
	if checkParams(capability{name: "bestaatNiet"}, opParams{}) == nil {
		t.Error("een capability zonder schema hoort alles te weigeren")
	}
}

// handlerGraph leest de broncode van dit pakket en volgt vanaf een route welke
// functies de handler gebruikt.
type handlerGraph struct {
	funcs  map[string]*ast.FuncDecl
	codecs map[string]map[string]string // collectionCodec, playlistCodec
	types  map[string]*ast.StructType
	routes map[string]ast.Expr
}

func readHandlers(t *testing.T) handlerGraph {
	t.Helper()
	g := handlerGraph{map[string]*ast.FuncDecl{}, map[string]map[string]string{}, map[string]*ast.StructType{}, map[string]ast.Expr{}}
	pkgs, err := parser.ParseDir(token.NewFileSet(), ".", func(f fs.FileInfo) bool { return !strings.HasSuffix(f.Name(), "_test.go") }, 0)
	if err != nil {
		t.Fatal(err)
	}
	for _, file := range pkgs["api"].Files {
		ast.Inspect(file, func(n ast.Node) bool {
			switch node := n.(type) {
			case *ast.FuncDecl:
				g.funcs[node.Name.Name] = node
			case *ast.TypeSpec:
				if st, ok := node.Type.(*ast.StructType); ok {
					g.types[node.Name.Name] = st
				}
			case *ast.ValueSpec:
				if len(node.Values) != 1 {
					return true
				}
				lit, ok := node.Values[0].(*ast.CompositeLit)
				if !ok {
					return true
				}
				if name, ok := lit.Type.(*ast.Ident); !ok || name.Name != "listCodec" {
					return true
				}
				fields := map[string]string{}
				for _, elt := range lit.Elts {
					kv := elt.(*ast.KeyValueExpr)
					if sel, ok := kv.Value.(*ast.SelectorExpr); ok {
						fields[kv.Key.(*ast.Ident).Name] = sel.Sel.Name
					}
				}
				g.codecs[node.Names[0].Name] = fields
			case *ast.CompositeLit:
				if len(node.Elts) != 2 {
					return true
				}
				if pattern, ok := routePattern(node.Elts[0]); ok {
					g.routes[pattern] = node.Elts[1]
				}
			}
			return true
		})
	}
	return g
}

// routePattern leest "PUT " + p + "/pad".
func routePattern(e ast.Expr) (string, bool) {
	outer, ok := e.(*ast.BinaryExpr)
	if !ok {
		return "", false
	}
	inner, ok := outer.X.(*ast.BinaryExpr)
	if !ok {
		return "", false
	}
	method, ok1 := inner.X.(*ast.BasicLit)
	path, ok2 := outer.Y.(*ast.BasicLit)
	if !ok1 || !ok2 {
		return "", false
	}
	m, _ := strconv.Unquote(method.Value)
	p, _ := strconv.Unquote(path.Value)
	return m + p, true
}

// reads zegt of de route de body en de query leest, en in welke structs van dit
// pakket ze de body decodeert.
func (g handlerGraph) reads(route ast.Expr) (body, query bool, structs []string) {
	codec := map[string]string{}
	seen := map[string]bool{}
	var visit func(ast.Node)
	call := func(name string) {
		if fn, ok := g.funcs[name]; ok && !seen[name] {
			seen[name] = true
			visit(fn.Body)
		}
	}
	visit = func(root ast.Node) {
		locals := map[string]string{}
		ast.Inspect(root, func(n ast.Node) bool {
			switch node := n.(type) {
			case *ast.ValueSpec:
				if typ, ok := node.Type.(*ast.Ident); ok {
					for _, name := range node.Names {
						locals[name.Name] = typ.Name
					}
				}
			case *ast.CallExpr:
				sel, ok := node.Fun.(*ast.SelectorExpr)
				if !ok || sel.Sel.Name != "decodeBody" && sel.Sel.Name != "decodeMemory" {
					return true
				}
				if ref, ok := node.Args[2].(*ast.UnaryExpr); ok {
					if target, ok := ref.X.(*ast.Ident); ok && g.types[locals[target.Name]] != nil {
						structs = append(structs, locals[target.Name])
					}
				}
			case *ast.SelectorExpr:
				x, isIdent := node.X.(*ast.Ident)
				if isIdent && x.Name == "r" && node.Sel.Name == "Body" {
					body = true
				}
				if inner, ok := node.X.(*ast.SelectorExpr); ok && inner.Sel.Name == "URL" && node.Sel.Name == "Query" {
					query = true
				}
				if isIdent && x.Name == "codec" {
					call(codec[node.Sel.Name])
				}
				if isIdent && x.Name == "s" {
					call(node.Sel.Name)
				}
				return !isIdent
			case *ast.Ident:
				if fields, ok := g.codecs[node.Name]; ok {
					codec = fields
				}
				call(node.Name)
			}
			return true
		})
	}
	// Alleen de handler zelf, niet de lagen eromheen (gate leest de body om te
	// klasseren en geeft hem ongewijzigd door).
	handler := route
	for {
		wrapped, ok := handler.(*ast.CallExpr)
		if !ok {
			break
		}
		sel := wrapped.Fun.(*ast.SelectorExpr)
		if !slices.Contains([]string{"authenticated", "ownDataWrite", "gate"}, sel.Sel.Name) {
			break
		}
		handler = wrapped.Args[len(wrapped.Args)-1]
	}
	if wrapped, ok := handler.(*ast.CallExpr); ok {
		for _, arg := range wrapped.Args {
			if name, ok := arg.(*ast.Ident); ok && g.codecs[name.Name] != nil {
				codec = g.codecs[name.Name]
			}
		}
	}
	visit(handler)
	return body, query, structs
}

// jsonFields geeft de veldnamen die encoding/json aan een struct koppelt.
func (g handlerGraph) jsonFields(name string) []string {
	var out []string
	for _, field := range g.types[name].Fields.List {
		if field.Tag == nil {
			continue
		}
		raw, _ := strconv.Unquote(field.Tag.Value)
		tag, _, _ := strings.Cut(reflect.StructTag(raw).Get("json"), ",")
		if tag != "" && tag != "-" {
			out = append(out, tag)
		}
	}
	slices.Sort(out)
	return out
}

// I1: het schema loopt niet uit de pas met de handlers. Een route die haar body
// niet leest heeft in het schema geen body, een route die hem leest wel; geen
// route leest een query; en waar de handler in een struct van dit pakket
// decodeert, zijn de velden dezelfde.
func TestG1RoutesReadWhatTheSchemaAllows(t *testing.T) {
	g := readHandlers(t)
	compared := 0
	for _, c := range capabilities {
		route, ok := g.routes[c.method+" "+c.path]
		if !ok {
			t.Errorf("%s: route %s %s niet gevonden", c.name, c.method, c.path)
			continue
		}
		fields, hasBody := bodySchema(t, c.name)
		body, query, structs := g.reads(route)
		if body != hasBody {
			t.Errorf("%s: de handler leest de body %v, het schema kent er een %v", c.name, body, hasBody)
		}
		// handleArtworkChoice leest de query om hem te weigeren.
		if query && c.name != "setArtworkPins" {
			t.Errorf("%s: de handler leest een query die het schema niet kent", c.name)
		}
		for _, name := range structs {
			compared++
			if got := g.jsonFields(name); !slices.Equal(got, fields) {
				t.Errorf("%s: %s leest %v, het schema kent %v", c.name, name, got, fields)
			}
		}
	}
	if compared < 18 {
		t.Errorf("maar %d structs vergeleken; de lezing van de broncode klopt niet meer", compared)
	}
}

// I3 en I4: elk id in het pad of in de body krijgt een naam in de preview, of
// staat hier met reden als uitzondering. Een nieuwe capability kan zo niet
// stil een doel weglaten.
func TestG1EveryIDIsNamedInThePreview(t *testing.T) {
	// field staat met zijn naam in changes; version_id heeft geen naam; de
	// overige id's in een body wijzen geen resource aan.
	exempt := map[string]bool{"deleteMetadataOverride.field": true, "createDownload.version_id": true}
	for _, c := range capabilities {
		for _, param := range pathParamNames(c.path) {
			named := lookupRoutes[c.name] == param || exempt[c.name+"."+param]
			for _, ref := range c.resources {
				named = named || ref.param == param
			}
			if !named {
				t.Errorf("%s: padparameter %s komt niet in de preview", c.name, param)
			}
		}
		if hasLookup(c) != (len(c.resources) > 0 && c.resources[0].param == targetItem) {
			t.Errorf("%s: opgezochte regel zonder item als eerste resource", c.name)
		}
		if n := summaryLabels(c); n > len(c.resources)+len(c.named) {
			t.Errorf("%s: de zin noemt %d resources", c.name, n)
		}
		for _, path := range idPaths(t, c.name) {
			if !slices.ContainsFunc(c.named, func(ref bodyRef) bool { return ref.path == path }) && !exempt[c.name+"."+path] {
				t.Errorf("%s: id %s in de body krijgt geen naam", c.name, path)
			}
		}
	}
}

// idPaths geeft de bodyvelden die in het schema een Id zijn, ook in een lijst
// en één object diep.
func idPaths(t *testing.T, name string) []string {
	t.Helper()
	var root struct {
		Properties map[string]map[string]any `json:"properties"`
		Defs       map[string]map[string]any `json:"$defs"`
	}
	for _, operation := range tools.Operations() {
		if operation.Name == name {
			if err := json.Unmarshal(operation.InputSchema, &root); err != nil {
				t.Fatal(err)
			}
		}
	}
	var out []string
	var walk func(schema map[string]any, path string)
	walk = func(schema map[string]any, path string) {
		if ref, ok := schema["$ref"].(string); ok {
			def := strings.TrimPrefix(ref, "#/$defs/")
			if def == "Id" {
				out = append(out, path)
				return
			}
			walk(root.Defs[def], path)
			return
		}
		if items, ok := schema["items"].(map[string]any); ok {
			walk(items, path)
		}
		if properties, ok := schema["properties"].(map[string]any); ok {
			for field, child := range properties {
				walk(child.(map[string]any), strings.TrimPrefix(path+"."+field, "."))
			}
		}
	}
	if body, ok := root.Properties["body"]; ok {
		walk(body, "")
	}
	return out
}
