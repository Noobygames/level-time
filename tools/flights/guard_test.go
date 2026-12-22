package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestParsePathsRejectsUnusableTables(t *testing.T) {
	cases := map[string]struct{ path, node string }{
		"umbenannte Spalte": {taxiPathCSV, strings.Replace(taxiPathNodeCSV, "Loc_0", "Pos_0", 1)},
		"nur Kopfzeile":     {"ID,FromTaxiNode,ToTaxiNode\n", taxiPathNodeCSV},
		"keine Strecke":     {"ID,FromTaxiNode,ToTaxiNode\n999,1,2\n", taxiPathNodeCSV},
	}
	for name, c := range cases {
		if _, err := ParsePaths("1.0", strings.NewReader(c.path), strings.NewReader(c.node)); err == nil {
			t.Errorf("%s: kein Fehler", name)
		}
	}
}

func TestWriteTimesKeepsFileWithoutMeasurements(t *testing.T) {
	out := filepath.Join(t.TempDir(), "times.lua")
	if err := os.WriteFile(out, []byte("alt"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := writeTimes(NewSnapshot(), out, "2026-12-22"); err == nil {
		t.Error("ohne Messungen: kein Fehler")
	}
	if data, err := os.ReadFile(out); err != nil || string(data) != "alt" {
		t.Errorf("Datei = %q, %v", data, err)
	}
}

func TestWriteFileReplacesOnlyOnSuccess(t *testing.T) {
	dir := t.TempDir()
	out := filepath.Join(dir, "data.lua")
	if err := os.WriteFile(out, []byte("alt"), 0o644); err != nil {
		t.Fatal(err)
	}
	cases := []struct {
		fail error
		want string
	}{{os.ErrInvalid, "alt"}, {nil, "neu"}}
	for _, c := range cases {
		err := writeFile(out, func(file *os.File) error {
			file.WriteString("neu")
			return c.fail
		})
		data, readErr := os.ReadFile(out)
		left, globErr := filepath.Glob(filepath.Join(dir, ".flights-*"))
		if (err != nil) != (c.fail != nil) || readErr != nil || string(data) != c.want || globErr != nil || len(left) != 0 {
			t.Errorf("fail=%v: err=%v data=%q left=%v", c.fail, err, data, left)
		}
	}
}
