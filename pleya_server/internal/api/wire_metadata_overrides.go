package api

import (
	"encoding/json"

	"github.com/edde746/plezy/pleya_server/internal/catalog"
)

// MetadataField en MetadataFields zijn uitsluitend de expliciete wirevormen van
// de zes geopende editorvelden, onafhankelijk van het interne catalogusmodel.
type MetadataField struct {
	Value  json.RawMessage `json:"value"`
	Source string          `json:"source"`
	Locked bool            `json:"locked"`
}
type MetadataFields struct {
	ItemID string                   `json:"item_id"`
	Fields map[string]MetadataField `json:"fields"`
}

func mapMetadataFields(in catalog.MetadataFields) MetadataFields {
	out := MetadataFields{ItemID: in.ItemID.String(), Fields: make(map[string]MetadataField, 6)}
	for _, name := range []string{"title", "year", "summary", "genres", "content_rating", "people"} {
		field := in.Fields[name]
		if name == "people" {
			field.Value = peopleFieldValue(field.Value)
		}
		out.Fields[name] = MetadataField{Value: field.Value, Source: field.Source, Locked: field.Locked}
	}
	return out
}

// peopleFieldValue geeft de opgeslagen personenlijst in de vorm van het
// contract. Een persoon die de providerronde zette draagt intern het
// persoonsnummer en een portretverwijzing; die gaan als external_ids
// respectievelijk helemaal niet de lijn op. Een lijst zonder die sleutels (een
// .nfo, een handmatige lijst) blijft byte voor byte wat ze was.
func peopleFieldValue(raw json.RawMessage) json.RawMessage {
	var people []map[string]json.RawMessage
	if json.Unmarshal(raw, &people) != nil {
		return raw
	}
	changed := false
	for _, person := range people {
		number, hasNumber := person["tmdb_id"]
		_, hasProfile := person["profile_ref"]
		if !hasNumber && !hasProfile {
			continue
		}
		changed = true
		delete(person, "tmdb_id")
		delete(person, "profile_ref")
		var n int
		if hasNumber && json.Unmarshal(number, &n) == nil && n > 0 {
			if ids, err := json.Marshal(ExternalIDs{TMDB: &n}); err == nil {
				person["external_ids"] = ids
			}
		}
	}
	if !changed {
		return raw
	}
	out, err := json.Marshal(people)
	if err != nil {
		return raw
	}
	return out
}
