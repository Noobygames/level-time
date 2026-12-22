package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

const manifestName = ".install-manifest.json"

// Manifest liegt im Addon-Ordner und merkt sich, welche Dateien der Installer besitzt.
type Manifest struct {
	Addon   string   `json:"addon"`
	Version string   `json:"version"`
	Files   []string `json:"files"`
	// Hashes: SHA-256 je installierter Datei. Stimmen Hash und Größe, wird die installierte Datei nicht gelesen
	// (über 2000 Aura-Texturen je Spielversion machten jeden Lauf langsam).
	Hashes      map[string]string `json:"hashes,omitempty"`
	Migrations  []string          `json:"migrations"`
	InstalledAt time.Time         `json:"installedAt"`
}

type FileStatus int

const (
	StatusNew FileStatus = iota
	StatusUpdated
	StatusUnchanged
)

type FileAction struct {
	Path   string
	Status FileStatus
}

type Plan struct {
	Flavor     Flavor
	Target     string
	Existing   *Manifest // nil, wenn kein Manifest vorhanden
	Legacy     bool      // Ordner existiert, aber ohne Manifest (alte manuelle Installation)
	Files      []FileAction
	Remove     []string
	Migrations []migration
	Hashes     map[string]string // SHA-256 der gewünschten Inhalte, landet im Manifest
	// ManifestStale: Dateien aktuell, aber dem Manifest fehlen Hashes (ältere Installation); RefreshManifest holt sie nach
	ManifestStale bool
}

func (p *Plan) Installed() bool {
	return p.Existing != nil || p.Legacy
}

// NeedsRestart: Änderungen an der .toc (oder Neuinstallation) erkennt WoW erst nach Neustart.
func (p *Plan) NeedsRestart() bool {
	return len(p.Files) > 0 && p.Files[0].Status != StatusUnchanged
}

func (p *Plan) HasChanges() bool {
	if len(p.Remove) > 0 || len(p.Migrations) > 0 {
		return true
	}
	for _, f := range p.Files {
		if f.Status != StatusUnchanged {
			return true
		}
	}
	return false
}

func BuildPlan(a *Addon, f Flavor) (*Plan, error) {
	target := filepath.Join(f.AddOnsDir(), a.Name)
	if err := ensureNotConfigPath(target); err != nil {
		return nil, err
	}
	p := &Plan{Flavor: f, Target: target, Hashes: make(map[string]string, len(a.Files))}

	info, err := os.Stat(target)
	switch {
	case errors.Is(err, fs.ErrNotExist):
	case err != nil:
		return nil, err
	case !info.IsDir():
		return nil, fmt.Errorf("%s ist kein Verzeichnis", target)
	default:
		// Symlink/Junction aufs Repo: der Installer würde seine eigenen Quelldateien überschreiben
		if src, err := os.Stat(a.Dir); err == nil && os.SameFile(info, src) {
			return nil, fmt.Errorf("%s zeigt auf den Quellordner %s", target, a.Dir)
		}
		m, err := readManifest(target)
		if err != nil {
			return nil, err
		}
		p.Existing = m
		p.Legacy = m == nil
	}

	for _, rel := range a.Files {
		want, err := a.ReadFile(rel)
		if err != nil {
			return nil, err
		}
		hash := hashOf(want)
		p.Hashes[rel] = hash
		dst := filepath.Join(target, filepath.FromSlash(rel))
		var status FileStatus
		if p.Existing != nil && p.Existing.Hashes[rel] == hash {
			status, err = compareSize(want, dst)
		} else {
			status, err = compareFile(want, dst)
		}
		if err != nil {
			return nil, err
		}
		p.Files = append(p.Files, FileAction{Path: rel, Status: status})
	}
	p.ManifestStale = p.Existing != nil && !sameHashes(p.Existing.Hashes, p.Hashes)

	if p.Existing != nil {
		p.Remove = staleFiles(p.Existing.Files, a.Files)
	}

	if err := planMigrations(p, a); err != nil {
		return nil, err
	}
	return p, nil
}

func (p *Plan) Apply(a *Addon) error {
	if err := p.forgetHashes(a); err != nil {
		return err
	}

	// .toc zuletzt: bricht das Kopieren ab, lädt das Spiel weiter die alte Dateiliste statt eines halben Addons
	files := append([]FileAction{}, p.Files...)
	sort.SliceStable(files, func(i, j int) bool { return !isToc(files[i].Path) && isToc(files[j].Path) })
	for _, f := range files {
		if f.Status == StatusUnchanged {
			continue
		}
		data, err := a.ReadFile(f.Path)
		if err != nil {
			return err
		}
		dst, err := safeJoin(p.Target, f.Path)
		if err != nil {
			return err
		}
		if err := writeFileAtomic(dst, data); err != nil {
			return fmt.Errorf("%s kopieren: %w", f.Path, err)
		}
	}

	for _, rel := range p.Remove {
		dst, err := safeJoin(p.Target, rel)
		if err != nil {
			return err
		}
		if err := os.Remove(dst); err != nil && !errors.Is(err, fs.ErrNotExist) {
			return fmt.Errorf("%s entfernen: %w", rel, err)
		}
	}

	applied := []string{}
	if p.Existing != nil {
		applied = append(applied, p.Existing.Migrations...)
	}
	for _, m := range p.Migrations {
		applied = append(applied, m.id)
	}

	return writeManifest(p.Target, &Manifest{
		Addon:       a.Name,
		Version:     a.Version,
		Files:       a.Files,
		Hashes:      p.Hashes,
		Migrations:  applied,
		InstalledAt: time.Now(),
	})
}

// forgetHashes: bricht das Kopieren ab, gelten die alten Hashes nicht mehr. Ohne sie vergleicht der nächste Lauf die
// Inhalte; die neuen Dateinamen stehen mit drin, damit eine Rückkehr zur alten Version sie wieder entfernt.
func (p *Plan) forgetHashes(a *Addon) error {
	if p.Existing == nil {
		return nil
	}
	m := *p.Existing
	m.Hashes = nil
	m.Files = append(append([]string{}, m.Files...), staleFiles(a.Files, m.Files)...)
	if err := writeManifest(p.Target, &m); err != nil {
		return fmt.Errorf("Manifest vor dem Kopieren schreiben: %w", err)
	}
	return nil
}

// RefreshManifest ergänzt die Hashes im Manifest einer unveränderten Installation, damit der nächste Lauf schnell ist
func (p *Plan) RefreshManifest() error {
	if p.Existing == nil {
		return nil
	}
	m := *p.Existing
	m.Hashes = p.Hashes
	return writeManifest(p.Target, &m)
}

func hashOf(data []byte) string {
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:])
}

func sameHashes(a, b map[string]string) bool {
	if len(a) != len(b) {
		return false
	}
	for k, v := range b {
		if a[k] != v {
			return false
		}
	}
	return true
}

// compareSize: Inhalt laut Manifest-Hash bereits installiert; nur noch prüfen, ob die Datei da ist und die Größe passt
// (fehlt sie oder wurde sie von Hand geändert, wird sie neu geschrieben)
func compareSize(want []byte, dst string) (FileStatus, error) {
	info, err := os.Stat(dst)
	switch {
	case errors.Is(err, fs.ErrNotExist):
		return StatusNew, nil
	case err != nil:
		return 0, err
	case info.Size() == int64(len(want)):
		return StatusUnchanged, nil
	default:
		return StatusUpdated, nil
	}
}

// ensureNotConfigPath: SavedVariables liegen unter WTF und werden niemals angefasst.
func ensureNotConfigPath(p string) error {
	for _, part := range strings.Split(filepath.ToSlash(filepath.Clean(p)), "/") {
		if strings.EqualFold(part, "WTF") {
			return fmt.Errorf("Pfad im Config-Verzeichnis (WTF) verweigert: %s", p)
		}
	}
	return nil
}

func safeJoin(base, rel string) (string, error) {
	joined := filepath.Join(base, filepath.FromSlash(rel))
	r, err := filepath.Rel(base, joined)
	if err != nil || r == ".." || strings.HasPrefix(r, ".."+string(filepath.Separator)) {
		return "", fmt.Errorf("Pfad außerhalb des Addon-Ordners: %s", rel)
	}
	if err := ensureNotConfigPath(joined); err != nil {
		return "", err
	}
	return joined, nil
}

// compareFile vergleicht den gewünschten Inhalt mit der installierten Datei
func compareFile(want []byte, dst string) (FileStatus, error) {
	have, err := os.ReadFile(dst)
	switch {
	case errors.Is(err, fs.ErrNotExist):
		return StatusNew, nil
	case err != nil:
		return 0, err
	case bytes.Equal(want, have):
		return StatusUnchanged, nil
	default:
		return StatusUpdated, nil
	}
}

// writeFileAtomic schreibt erst in eine temporäre Datei und benennt dann um,
// damit WoW nie eine halb geschriebene Datei liest.
func isToc(rel string) bool { return strings.HasSuffix(rel, ".toc") }

func writeFileAtomic(dst string, data []byte) error {
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(filepath.Dir(dst), ".install-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err := tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), dst)
}

func staleFiles(old, current []string) []string {
	keep := make(map[string]bool, len(current))
	for _, f := range current {
		keep[strings.ToLower(f)] = true
	}
	var stale []string
	for _, f := range old {
		if !keep[strings.ToLower(f)] {
			stale = append(stale, f)
		}
	}
	sort.Strings(stale)
	return stale
}

func readManifest(dir string) (*Manifest, error) {
	data, err := os.ReadFile(filepath.Join(dir, manifestName))
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var m Manifest
	// Defekt (halb geschrieben) wie fehlend: die Installation wird dann wie eine manuelle übernommen
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, nil
	}
	return &m, nil
}

func writeManifest(dir string, m *Manifest) error {
	data, err := json.MarshalIndent(m, "", "  ")
	if err != nil {
		return err
	}
	return writeFileAtomic(filepath.Join(dir, manifestName), append(data, '\n'))
}
