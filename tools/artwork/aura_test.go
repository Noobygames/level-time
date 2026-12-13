package main

import (
	"bytes"
	"testing"
)

// Gesamtgröße der Aura-Dateien aller Arten (TGA unkomprimiert, 32 Bit): 50 Stile x (4 Formen x 6 Stufen + 4 Schicht-Formen
// x 5 Stufen; volle Schichten sind große Bilder)
const auraBudgetBytes = 150 << 20

func TestAuraPieces(t *testing.T) {
	total := 0
	for _, theme := range auraStyleOrder {
		if n := len(auraStyleSets[theme]()); n != 5 {
			t.Fatalf("%s: %d Stile, erwartet 5", theme, n)
		}
		pieces, err := auraPieces(theme)
		if err != nil {
			t.Fatal(err)
		}
		want := 0
		for _, sh := range auraShapes() {
			want += auraSteps + 1
			if sh.maxOf != "" {
				want--
			}
		}
		if len(pieces) != 5*want {
			t.Fatalf("%s: %d Bilder", theme, len(pieces))
		}
		for name, p := range pieces {
			if p.w != pow2(p.w) || p.h != pow2(p.h) || p.w > auraSize || p.h > auraSize {
				t.Errorf("%s %s: Größe %dx%d keine Zweierpotenz bis %d", theme, name, p.w, p.h, auraSize)
			}
			var buf bytes.Buffer
			if err := writeTGA(&buf, p.img); err != nil {
				t.Fatal(err)
			}
			total += buf.Len()
		}
	}
	if total > auraBudgetBytes {
		t.Errorf("Aura-Dateien zusammen %d Byte, Budget %d", total, auraBudgetBytes)
	}
}

// Kein Stil darf am Rand des 256er Ankers abgeschnitten werden (dort endet die Textur im Spiel)
func TestAuraNotClipped(t *testing.T) {
	for _, theme := range auraStyleOrder {
		for si, st := range auraStyleSets[theme]() {
			for hi, sh := range auraShapes() {
				for k := 1; k <= auraSteps+1; k++ {
					img := renderStep(st, sh, k, auraSeedOf(si, hi, k), 1)
					edge := 0
					for i := 0; i < auraSize; i++ {
						for _, p := range [][2]int{{i, 0}, {i, auraSize - 1}, {0, i}, {auraSize - 1, i}} {
							if img.NRGBAAt(p[0], p[1]).A > 40 {
								edge++
							}
						}
					}
					if edge > 0 {
						t.Errorf("%s %s %s Stufe %d: %d Pixel am Rand", theme, st.name, sh.key, k, edge)
					}
				}
			}
		}
	}
}

func TestAuraDeterministic(t *testing.T) {
	st, sh := auraStyleSets["Lightning"]()[0], auraShapes()[0]
	a, b := renderStep(st, sh, 3, auraSeedOf(0, 0, 3), 1), renderStep(st, sh, 3, auraSeedOf(0, 0, 3), 1)
	if !bytes.Equal(a.Pix, b.Pix) {
		t.Error("Bild nicht deterministisch")
	}
}

// Schicht-Formen: zwischen zwei Ringen bleibt eine dunkle Fuge (sonst verschmelzen fünf Schichten unter ADD zu einer
// weißen Fläche). Ringe 2 und 3 liegen bei Radius 38 und 52; auf Radius 45 rechts der Mitte deckt keiner mehr als
// gapAlpha (Pixelmitte liegt 6,5 statt 7 vom Ring 3).
func TestAuraLayersKeepGap(t *testing.T) {
	var ring auraShape
	for _, sh := range auraShapes() {
		if sh.key == "RingLayers" {
			ring = sh
		}
	}
	const gapAlpha = 32
	x, y := int(auraCenter+45), int(auraCenter)
	for _, theme := range auraStyleOrder {
		for si, st := range auraStyleSets[theme]() {
			for _, k := range []int{2, 3} {
				if a := renderStep(st, ring, k, auraSeedOf(si, 4, k), 1).NRGBAAt(x, y).A; a > gapAlpha {
					t.Errorf("%s %s Ring %d: Deckkraft %d in der Fuge", theme, st.name, k, a)
				}
			}
		}
	}
}
