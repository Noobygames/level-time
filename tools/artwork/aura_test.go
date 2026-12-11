package main

import (
	"bytes"
	"testing"
)

// Gesamtgröße der Aura-Dateien aller Themen (TGA unkomprimiert, 32 Bit)
const auraBudgetBytes = 3 << 20

func TestAuraSprites(t *testing.T) {
	if n := len(auraThemes()); n != 10 {
		t.Fatalf("Themen = %d, erwartet 10", n)
	}
	total := 0
	for _, th := range auraThemes() {
		files := auraFiles(th)
		if len(files) != auraVariants+2 {
			t.Fatalf("%s: %d Dateien, erwartet %d", th.key, len(files), auraVariants+2)
		}
		for name, img := range files {
			if b := img.Bounds(); b.Dx() != auraMotifSize || b.Dy() != auraMotifSize {
				t.Fatalf("%s: Größe %v", name, b)
			}
			visible, edge, hot := 0, 0, 0
			for y := 0; y < auraMotifSize; y++ {
				for x := 0; x < auraMotifSize; x++ {
					p := img.NRGBAAt(x, y)
					if p.A > 8 {
						visible++
						if x < 2 || y < 2 || x > auraMotifSize-3 || y > auraMotifSize-3 {
							edge++
						}
					}
					if p.A > 200 && int(p.R)+int(p.G)+int(p.B) > 450 {
						hot++
					}
				}
			}
			if visible < 150 {
				t.Errorf("%s: fast leer (%d sichtbare Pixel)", name, visible)
			}
			if edge != 0 {
				t.Errorf("%s: Bild am Rand abgeschnitten (%d Pixel)", name, edge)
			}
			if hot == 0 {
				t.Errorf("%s: kein heller Kern", name)
			}
			var a, b bytes.Buffer
			if writeTGA(&a, img) != nil || writeTGA(&b, auraFiles(th)[name]) != nil || !bytes.Equal(a.Bytes(), b.Bytes()) {
				t.Errorf("%s: nicht deterministisch", name)
			}
			total += a.Len()
		}
	}
	if total > auraBudgetBytes {
		t.Errorf("Aura-Dateien zusammen %d Byte, Budget %d", total, auraBudgetBytes)
	}
}

func TestAuraLayouts(t *testing.T) {
	want := map[string][]int{"Ring": {2, 2, 2, 2, 2}, "Top": {1, 1, 1, 1, 1}, "Sides": {2, 2, 2, 2, 2}}
	for _, l := range auraLayouts {
		if len(l.steps) != 5 {
			t.Errorf("%s: %d Stufen", l.name, len(l.steps))
		}
		for k, s := range l.steps {
			if len(s) != want[l.name][k] {
				t.Errorf("%s Stufe %d: %d Motive", l.name, k+1, len(s))
			}
		}
	}
}
