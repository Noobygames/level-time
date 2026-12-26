package main

import (
	"bytes"
	"image"
	"math"
	"sync/atomic"
	"testing"
)

// Gesamtgröße der Aura-Dateien aller Arten (TGA unkomprimiert, 32 Bit): 50 Stile x (4 Formen x 6 Stufen + 4 Schicht-Formen
// x 5 Stufen; volle Schichten sind große Bilder)
const auraBudgetBytes = 150 << 20

func TestAuraPieces(t *testing.T) {
	var total atomic.Int64
	t.Run("themes", func(t *testing.T) { // Gruppe: kehrt erst zurück, wenn alle parallelen Themen fertig sind
		for _, theme := range auraStyleOrder {
			t.Run(theme, func(t *testing.T) {
				t.Parallel()
				total.Add(checkAuraPieces(t, theme))
			})
		}
	})
	if total.Load() > auraBudgetBytes {
		t.Errorf("Aura-Dateien zusammen %d Byte, Budget %d", total.Load(), auraBudgetBytes)
	}
}

// checkAuraPieces prüft Anzahl und Größe aller Bilder eines Themas; Rückgabe: Dateigröße zusammen
func checkAuraPieces(t *testing.T, theme string) int64 {
	if n := len(auraStyleSets[theme]()); n != 5 {
		t.Fatalf("%d Stile, erwartet 5", n)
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
		t.Fatalf("%d Bilder, erwartet %d", len(pieces), 5*want)
	}
	total := 0
	for name, p := range pieces {
		if p.w != pow2(p.w) || p.h != pow2(p.h) || p.w > auraSize || p.h > auraSize {
			t.Errorf("%s: Größe %dx%d keine Zweierpotenz bis %d", name, p.w, p.h, auraSize)
		}
		var buf bytes.Buffer
		if err := writeTGA(&buf, p.img); err != nil {
			t.Fatal(err)
		}
		total += buf.Len()
	}
	return int64(total)
}

// Kein Stil darf am Rand des 256er Ankers abgeschnitten werden (dort endet die Textur im Spiel)
func TestAuraNotClipped(t *testing.T) {
	for _, theme := range auraStyleOrder {
		t.Run(theme, func(t *testing.T) {
			t.Parallel()
			for si, st := range auraStyleSets[theme]() {
				for hi, sh := range auraShapes() {
					for k := 1; k <= auraSteps+1; k++ {
						if edge := edgePixels(renderStep(st, sh, k, auraSeedOf(si, hi, k), 1)); edge > 0 {
							t.Errorf("%s %s Stufe %d: %d Pixel am Rand", st.name, sh.key, k, edge)
						}
					}
				}
			}
		})
	}
}

// edgePixels: sichtbare Pixel auf den vier Randlinien
func edgePixels(img *image.NRGBA) int {
	edge := 0
	for i := 0; i < auraSize; i++ {
		for _, p := range [][2]int{{i, 0}, {i, auraSize - 1}, {0, i}, {auraSize - 1, i}} {
			if img.NRGBAAt(p[0], p[1]).A > auraEdgeAlpha {
				edge++
			}
		}
	}
	return edge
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

// auraLight: Licht (Alpha x Helligkeit je Pixel, Kanäle bei 1 abgeschnitten) der Stufen 1..5 unter ADD übereinander
// und mit dem Max-Bild darüber
// Zweites Maß: beleuchtete Fläche (Pixel mit Helligkeit über auraLitLevel), siehe TestAuraMaxAddsLight.
func auraLight(st auraStyle, sh auraShape, si, hi int) (steps, withMax, stepsArea, withMaxArea float64) {
	var sum [auraSize * auraSize][3]float64
	var area float64
	light := func() float64 {
		total := 0.0
		area = 0
		for _, p := range sum {
			l := 0.2126*math.Min(1, p[0]) + 0.7152*math.Min(1, p[1]) + 0.0722*math.Min(1, p[2])
			total += l
			if l > auraLitLevel {
				area++
			}
		}
		return total
	}
	for k := 1; k <= auraSteps+1; k++ {
		shape, idx := sh, hi
		if k > auraSteps && sh.maxOf != "" { // Schicht-Formen nehmen das Max-Bild ihrer Grundform
			for i, o := range auraShapes() {
				if o.key == sh.maxOf {
					shape, idx = o, i
				}
			}
		}
		if k > auraSteps {
			steps = light()
			stepsArea = area
		}
		img := renderStep(st, shape, k, auraSeedOf(si, idx, k), 1)
		for i := 0; i < auraSize*auraSize; i++ {
			p := img.NRGBAAt(i%auraSize, i/auraSize)
			a := float64(p.A) / 255
			sum[i][0] += a * float64(p.R) / 255
			sum[i][1] += a * float64(p.G) / 255
			sum[i][2] += a * float64(p.B) / 255
		}
	}
	withMax = light()
	return steps, withMax, stepsArea, area
}

// Volle Stapel müssen sofort auffallen: das Max-Bild bringt mindestens auraMaxMinGain mehr Licht (oder beleuchtete Fläche)
// als die Stufen 1..5 allein (LT-777; LT-778: 0,35 statt 0,40, weil das Max-Bild kein breites Band mehr ist)
// Das Max-Bild ist ein schmaler Rand mit Motivstücken, kein breites Band (das sättigt bei ADD und löscht das Motiv aus).
// Darum zählt entweder das Licht oder die beleuchtete Fläche (Helligkeit > auraLitLevel): Schicht-Formen haben fünf helle
// Ringe, neben denen ein einzelner Rand wenig Licht, aber deutlich mehr Fläche bringt.
const (
	auraMaxMinGain = 0.35
	auraLitLevel   = 0.3
	// Schicht-Formen zeigen mit den Stufen 1..5 schon fünf volle Ringe; das Max-Bild der Grundform (ein Ring) kann dort
	// ohne Band nicht +40 % bringen, es muss aber sichtbar etwas dazugeben
	auraMaxMinGainLayers = 0.05
	// Seiten: zwei schmale Säulen, der schmale Rand und die Motivstücke des Max-Bilds bringen dort etwas weniger
	auraMaxMinGainSides = 0.25
)

func TestAuraMaxAddsLight(t *testing.T) {
	for _, theme := range auraStyleOrder {
		t.Run(theme, func(t *testing.T) {
			t.Parallel()
			for si, st := range auraStyleSets[theme]() {
				for hi, sh := range auraShapes() {
					steps, withMax, stepsArea, withMaxArea := auraLight(st, sh, si, hi)
					gain, areaGain := withMax/steps-1, withMaxArea/stepsArea-1
					want := auraMaxMinGain
					if sh.maxOf != "" {
						want = auraMaxMinGainLayers
					} else if sh.key == "Sides" {
						want = auraMaxMinGainSides
					}
					if gain < want && areaGain < want {
						t.Errorf("%s %s: Max bringt nur %+.0f %% Licht und %+.0f %% Fläche (mindestens %+.0f %%)", st.name, sh.key, gain*100, areaGain*100, want*100)
					}
				}
			}
		})
	}
}
