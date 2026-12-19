package main

import (
	"fmt"
	"image"
	"os"
	"path/filepath"
	"strings"
)

// Export der Stapel-Auren für Cooldown Time: je Schadensart, Stil (1..5), Form und Stufe (1..5, Max) ein eng
// zugeschnittenes Bild <Ordner>/<Art>/<Stil>_<Form>_<Stufe>.tga (Kantenlängen Zweierpotenzen). Formen mit zwei Armen
// (Kreis, Kapsel, Seiten) liefern nur den rechten Arm; Lua spiegelt ihn nach links. Wo jedes Bild im 256er Anker liegt,
// steht in der erzeugten Datei CooldownTime_Core/UI/AuraStyleData.lua (x, y, Breite, Höhe; x/y = linke obere Ecke).
// Klassische Stile (aura_legacy.go) hängen als Stile 6.. an die erzeugten an, ihre Bilder sind fertig im Ordner.
// Schicht-Formen (maxOf) haben kein eigenes Max-Bild: Lua nimmt das der Grundform (maxShape in AuraStyleData).

// auraPiece: zugeschnittenes Bild und seine Lage im 256er Anker
type auraPiece struct {
	img        *image.NRGBA
	x, y, w, h int
}

func pow2(n int) int {
	p := 8
	for p < n {
		p *= 2
	}
	return p
}

// auraEdgeAlpha: Alpha, ab dem ein Pixel als sichtbar gilt (gleiche Schwelle wie edge_alpha der Sprite-Prüfung, tools/sprites)
const auraEdgeAlpha = 8

// cropPiece schneidet das Bild auf die sichtbaren Pixel zu (auf Zweierpotenzen erweitert, mittig um den Inhalt); ein Rand
// von einem Pixel bleibt frei, damit der Zuschnitt keinen leisen Schweif abschneidet
func cropPiece(src *image.NRGBA) (auraPiece, bool) {
	x0, y0, x1, y1 := auraSize, auraSize, -1, -1
	for y := 0; y < auraSize; y++ {
		for x := 0; x < auraSize; x++ {
			if src.NRGBAAt(x, y).A > auraEdgeAlpha {
				x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
			}
		}
	}
	if x1 < 0 {
		return auraPiece{}, false
	}
	x0, y0, x1, y1 = x0-1, y0-1, x1+1, y1+1
	w, h := min(pow2(x1-x0+1), auraSize), min(pow2(y1-y0+1), auraSize)
	px, py := x0-(w-(x1-x0+1))/2, y0-(h-(y1-y0+1))/2
	out := image.NewNRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			if sx, sy := px+x, py+y; sx >= 0 && sy >= 0 && sx < auraSize && sy < auraSize {
				out.SetNRGBA(x, y, src.NRGBAAt(sx, sy))
			}
		}
	}
	return auraPiece{out, px, py, w, h}, true
}

// auraStepName: Dateiteil der Stufe (1..5 oder Max)
func auraStepName(k int) string {
	if k > auraSteps {
		return "Max"
	}
	return fmt.Sprint(k)
}

// auraPieces: alle Bilder einer Schadensart, Schlüssel "<Stil>_<Form>_<Stufe>"
func auraPieces(theme string) (map[string]auraPiece, error) {
	set, ok := auraStyleSets[theme]
	if !ok {
		return nil, fmt.Errorf("keine Stile für %s", theme)
	}
	pieces := map[string]auraPiece{}
	for si, st := range set() {
		for hi, sh := range auraShapes() {
			for k := 1; k <= auraSteps+1; k++ {
				if k > auraSteps && sh.maxOf != "" {
					continue
				}
				name := fmt.Sprintf("%d_%s_%s", si+1, sh.key, auraStepName(k))
				piece, ok := cropPiece(renderStep(st, sh, k, auraSeedOf(si, hi, k), 1))
				if !ok {
					return nil, fmt.Errorf("%s %s: leeres Bild", theme, name)
				}
				pieces[name] = piece
			}
		}
	}
	return pieces, nil
}

func runAuras(dir, dataPath string) error {
	var lua strings.Builder
	lua.WriteString("-- Erzeugt von tools/artwork (make artwork, aura_export.go): nicht von Hand ändern.\n")
	lua.WriteString("-- Lage der Stapel-Aura-Bilder im 256er Anker: pieces[Art][Stil][Form][Stufe 1..5, 6 = Max] = { x, y, Breite, Höhe }\n")
	lua.WriteString("-- (x/y = linke obere Ecke). mirrored: die Form hat zwei Arme, das Bild ist der rechte, Lua spiegelt ihn nach links.\n")
	lua.WriteString("-- maxShape: Schicht-Formen ohne eigenes Max-Bild nehmen das der genannten Form.\n")
	lua.WriteString("CooldownTimeCore.Define(\"UI/AuraStyleData\", function(_, ns)\nns.AuraStyleData = {\n  mirrored = {\n")
	for _, sh := range auraShapes() {
		fmt.Fprintf(&lua, "    %s = %t,\n", sh.key, len(sh.paths) > 1)
	}
	lua.WriteString("  },\n  maxShape = {\n")
	for _, sh := range auraShapes() {
		if sh.maxOf != "" {
			fmt.Fprintf(&lua, "    %s = %q,\n", sh.key, sh.maxOf)
		}
	}
	lua.WriteString("  },\n  pieces = {\n")
	for _, theme := range auraStyleOrder {
		pieces, err := auraPieces(theme)
		if err != nil {
			return err
		}
		fmt.Fprintf(&lua, "    %s = {\n", theme)
		for si := range auraStyleSets[theme]() {
			lua.WriteString("      {\n")
			for _, sh := range auraShapes() {
				fmt.Fprintf(&lua, "        %s = {", sh.key)
				for k := 1; k <= auraSteps+1; k++ {
					name := fmt.Sprintf("%d_%s_%s", si+1, sh.key, auraStepName(k))
					if k > auraSteps && sh.maxOf != "" {
						p := pieces[fmt.Sprintf("%d_%s_%s", si+1, sh.maxOf, auraStepName(k))]
						fmt.Fprintf(&lua, " {%d,%d,%d,%d},", p.x, p.y, p.w, p.h)
						continue
					}
					p := pieces[name]
					fmt.Fprintf(&lua, " {%d,%d,%d,%d},", p.x, p.y, p.w, p.h)
					img := p.img
					if err := writeFile(filepath.Join(dir, theme, name+".tga"), func(f *os.File) error { return writeTGARLE(f, img) }); err != nil {
						return err
					}
				}
				lua.WriteString(" },\n")
			}
			lua.WriteString("      },\n")
		}
		for _, style := range auraLegacyPieces[theme] {
			lua.WriteString("      {\n")
			for _, row := range style {
				lua.WriteString("        " + row + "\n")
			}
			lua.WriteString("      },\n")
		}
		lua.WriteString("    },\n")
		fmt.Printf("Aura: %s\n", filepath.Join(dir, theme))
	}
	lua.WriteString("  },\n}\nend)\n")
	return writeFile(dataPath, func(f *os.File) error { _, err := f.WriteString(lua.String()); return err })
}
