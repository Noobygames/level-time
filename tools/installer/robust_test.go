package main

import (
	"bufio"
	"io"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func apply(t *testing.T, a *Addon, f Flavor) *Plan {
	t.Helper()
	p, err := BuildPlan(a, f)
	if err != nil {
		t.Fatal(err)
	}
	if err := p.Apply(a); err != nil {
		t.Fatal(err)
	}
	return p
}

func TestRollbackAfterAbortedUpdate(t *testing.T) {
	a, f := setup(t)
	target := apply(t, a, f).Target

	// Update bricht ab: Locales.lua (gleiche Größe) und eine neue Datei sind schon kopiert, dann fehlt eine Quelle
	writeFile(t, filepath.Join(a.Dir, "Locales.lua"), "LOCALES")
	writeFile(t, filepath.Join(a.Dir, "New.lua"), "new")
	old := a.Files
	a.Files = []string{"Locales.lua", "New.lua", "LevelTimer.lua", "LevelTimer.toc"}
	p, err := BuildPlan(a, f)
	if err != nil {
		t.Fatal(err)
	}
	p.Files[2].Status = StatusUpdated
	if err := os.Remove(filepath.Join(a.Dir, "LevelTimer.lua")); err != nil {
		t.Fatal(err)
	}
	if err := p.Apply(a); err == nil {
		t.Fatal("Abbruch erwartet")
	}

	writeFile(t, filepath.Join(a.Dir, "Locales.lua"), "locales")
	writeFile(t, filepath.Join(a.Dir, "LevelTimer.lua"), "core v2")
	a.Files = old
	apply(t, a, f)
	if got := readFile(t, filepath.Join(target, "Locales.lua")); got != "locales" {
		t.Errorf("Locales.lua = %q", got)
	}
	if _, err := os.Stat(filepath.Join(target, "New.lua")); !os.IsNotExist(err) {
		t.Errorf("New.lua blieb liegen: %v", err)
	}
}

func TestBrokenManifestDoesNotBlockInstall(t *testing.T) {
	a, f := setup(t)
	target := apply(t, a, f).Target
	for _, broken := range []string{"", `{"addon":`} {
		writeFile(t, filepath.Join(target, manifestName), broken)
		writeFile(t, filepath.Join(a.Dir, "LevelTimer.lua"), "core v3"+broken)
		apply(t, a, f)
		if m, err := readManifest(target); err != nil || m == nil {
			t.Errorf("%q: Manifest = %+v, %v", broken, m, err)
		}
	}
}

func TestClosedInputIsNotYes(t *testing.T) {
	cases := []struct {
		input   string
		wantOK  bool
		wantErr bool
	}{
		{"", false, true},
		{"j", true, false},
		{"\n", true, false},
		{"n\n", false, false},
	}
	for _, c := range cases {
		w := &wizard{in: bufio.NewReader(strings.NewReader(c.input)), out: io.Discard}
		ok, err := w.confirm("?")
		if ok != c.wantOK || (err != nil) != c.wantErr {
			t.Errorf("%q: ok = %v, err = %v", c.input, ok, err)
		}
	}
}
