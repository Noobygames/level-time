package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestLoadRejectsWrongFieldTypes(t *testing.T) {
	for _, content := range []string{`{"instance":"X","instanceMapID":"36"}`, `{"instance":1}`} {
		dir := t.TempDir()
		if err := os.WriteFile(filepath.Join(dir, "x.json"), []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
		if _, _, err := load(dir); err == nil {
			t.Errorf("%s: kein Fehler", content)
		}
	}
}

func TestUnitsWithoutNpcID(t *testing.T) {
	text := []mechanic{{En: "a", De: "b"}}
	got := unitsWithoutNpcID([]unit{{Name: "Ohne ID", Mechanics: text}, {Name: "Mit ID", NpcID: 1, Mechanics: text}, {Name: "Ohne Text"}})
	if len(got) != 1 || got[0] != "Ohne ID" {
		t.Errorf("got %v", got)
	}
}
