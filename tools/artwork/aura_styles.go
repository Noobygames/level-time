package main

import (
	"fmt"
	"image"
	"image/png"
	"math"
	"math/rand"
	"os"
	"path/filepath"
)

// Stil-Vorschläge für Stapel-Auren (`-aura-styles Ordner`): pro Schadensart fünf Stile, jeder auf vier Formen
// (Kreis, Kapsel, Bogen oben, Seiten). Anders als die alten Motive (aura.go) folgt jede Form ihrem eigenen Pfad: der
// Stil bekommt für Stufe k die Teilstrecke(n) des Pfads und zeichnet dort sein Stück. Jede Stufe ist ein eigenes Bild
// (im Spiel eine eigene Textur, die Blizzard im Kampf nur ein- und ausblendet), Max liegt zusätzlich darüber.
// Nur Vorschläge zur Auswahl: die gewählten Stile kommen später als TGA ins Addon.

// auraSpot: Punkt auf einem Pfad, n = Winkel der Außennormale (Bildkoordinaten, y nach unten), t = 0..1 entlang der
// ganzen Strecke
type auraSpot struct {
	p    pt
	n, t float64
}

// tangent: Richtung entlang der Strecke
func (s auraSpot) tangent() float64 { return s.n + math.Pi/2 }

// out: Punkt um d nach außen und v entlang verschoben
func (s auraSpot) out(d, v float64) pt {
	tan := s.tangent()
	return pt{s.p.x + math.Cos(s.n)*d + math.Cos(tan)*v, s.p.y + math.Sin(s.n)*d + math.Sin(tan)*v}
}

// auraShape: Form mit Pfaden; segments(k, arms) = Teilstrecken der Stufe k (1..5) auf den ersten arms Armen, paths =
// ganze Strecken je Arm (für Max; mehr als eine = gespiegelte Form)
type auraShape struct {
	key      string // Dateiname und Schlüssel in Lua
	name     string // Beschriftung der Vorschau
	paths    [][]auraSpot
	segments func(k, arms int) [][]auraSpot
	maxOf    string  // Form, deren Max-Bild diese Form mitbenutzt (spart Dateien); leer = eigenes Max
	layerGap float64 // Schicht-Formen: Abstand benachbarter Schichten (Breite der Maske, layerMask); 0 = keine Schichten
}

const (
	auraSteps      = 5
	auraPathPoints = 200 // Abtastpunkte je ganzer Strecke
	auraLayerParts = 3   // Teile je Schicht (weniger als auraSteps: dünnere Schichten, die sich nicht zu einer Fläche verbinden)
)

// sample tastet eine Kurve f(t) -> Punkt ab; die Normale zeigt von ref weg (nach außen)
func samplePath(f func(t float64) pt, ref pt) []auraSpot {
	spots := make([]auraSpot, auraPathPoints+1)
	for i := range spots {
		t := float64(i) / auraPathPoints
		a, b := f(math.Max(0, t-0.002)), f(math.Min(1, t+0.002))
		tan := math.Atan2(b.y-a.y, b.x-a.x)
		p, n := f(t), tan-math.Pi/2
		if math.Cos(n)*(p.x-ref.x)+math.Sin(n)*(p.y-ref.y) < 0 {
			n += math.Pi
		}
		spots[i] = auraSpot{p, n, t}
	}
	return spots
}

// slice: Teil [t0, t1] einer Strecke
func slice(path []auraSpot, t0, t1 float64) []auraSpot {
	var out []auraSpot
	for _, s := range path {
		if s.t >= t0-1e-9 && s.t <= t1+1e-9 {
			out = append(out, s)
		}
	}
	return out
}

// mirrored: zwei Arme (links/rechts) wachsen gleichzeitig, Stufe k = k-tes Fünftel jedes Arms
func mirrored(paths [][]auraSpot) func(k, arms int) [][]auraSpot {
	return func(k, arms int) [][]auraSpot {
		var segs [][]auraSpot
		for _, p := range paths[:arms] {
			segs = append(segs, slice(p, float64(k-1)/auraSteps, float64(k)/auraSteps))
		}
		return segs
	}
}

// layered: Stufe k = ganze Schicht k (layers[k-1], je Arm ein Pfad). Die Stile sind auf ein Fünftel einer Strecke
// abgestimmt, darum bekommt jede Schicht ihre Strecke in fünf Teilen (gleiche Dichte wie beim Wachsen entlang der Form).
func layered(layers [][][]auraSpot) func(k, arms int) [][]auraSpot {
	return func(k, arms int) [][]auraSpot {
		var segs [][]auraSpot
		// jede zweite Schicht um eine halbe Teilstrecke versetzt: sonst liegen die Motive aller Schichten auf denselben
		// Strahlen und bilden zusammen einen Stern
		shift := float64(k%2) * 0.5
		for _, p := range layers[k-1][:arms] {
			for part := 0; part <= auraLayerParts; part++ {
				t0 := math.Max(0, (float64(part)-shift)/auraLayerParts)
				t1 := math.Min(1, (float64(part)+1-shift)/auraLayerParts)
				if t1-t0 > 0.05 {
					segs = append(segs, slice(p, t0, t1))
				}
			}
		}
		return segs
	}
}

// layerPaths: Pfade je Schicht 1..5; path(k) liefert die Arme der Schicht k
func layerPaths(path func(k int) [][]auraSpot) [][][]auraSpot {
	layers := make([][][]auraSpot, auraSteps)
	for k := 1; k <= auraSteps; k++ {
		layers[k-1] = path(k)
	}
	return layers
}

func auraShapes() []auraShape {
	const cx, cy = auraCenter, auraCenter
	// Kreis (Radius r): zwei Arme von oben über die Seiten nach unten
	ring := func(r, side float64) func(t float64) pt {
		return func(t float64) pt {
			a := -math.Pi/2 + side*t*math.Pi
			return pt{cx + math.Cos(a)*r, cy + math.Sin(a)*r}
		}
	}
	// Kapsel (Pille, hochkant): Halbkreise oben/unten (Radius rw), gerade Seiten dazwischen; Arme von oben nach unten
	const straightHalf = 18.0
	capsule := func(rw, side float64) func(t float64) pt {
		capLen := math.Pi*rw/2*2 + 2*straightHalf // halber Umfang
		return func(t float64) pt {
			s := t * capLen
			q := math.Pi * rw / 2
			switch {
			case s < q: // oberer Viertelbogen
				a := -math.Pi/2 + side*s/rw
				return pt{cx + math.Cos(a)*rw, cy - straightHalf + math.Sin(a)*rw}
			case s < q+2*straightHalf:
				return pt{cx + side*rw, cy - straightHalf + (s - q)}
			default:
				a := (s - q - 2*straightHalf) / rw
				ang := a
				if side < 0 {
					ang = math.Pi - a
				}
				return pt{cx + math.Cos(ang)*rw, cy + straightHalf + math.Sin(ang)*rw}
			}
		}
	}
	// Bogen oben: Bogen über dem Kopf (Scheitel bei y = topApex + down), von links nach rechts; so breit wie der Kreis
	const topApex, topRadius, topSpan = 50.0, 120.0, 0.85
	topMid := pt{cx, topApex + topRadius}
	top := func(down float64) func(t float64) pt {
		return func(t float64) pt {
			a := -math.Pi/2 - topSpan + 2*topSpan*t
			return pt{cx + math.Cos(a)*topRadius, topMid.y + down + math.Sin(a)*topRadius}
		}
	}
	// Seiten: leicht nach außen gewölbte Säulen links und rechts (Abstand x zur Mitte), von unten nach oben
	sideCol := func(x, side float64) func(t float64) pt {
		return func(t float64) pt {
			return pt{cx + side*(x+14*math.Sin(math.Pi*t)), 222 - 180*t}
		}
	}
	mid := pt{cx, cy}
	arms := func(f func(side float64) func(t float64) pt) [][]auraSpot {
		return [][]auraSpot{samplePath(f(1), mid), samplePath(f(-1), mid)}
	}
	ringPaths := arms(func(side float64) func(t float64) pt { return ring(86, side) })
	// Kapsel fast so breit wie der Kreis (sonst wirkt sie im gleichen Anker klein)
	const capRadius = 70.0
	capPaths := arms(func(side float64) func(t float64) pt { return capsule(capRadius, side) })
	topPaths := [][]auraSpot{samplePath(top(0), topMid)}
	sidePaths := arms(func(side float64) func(t float64) pt { return sideCol(70, side) })
	// Schichten: Stufe k ist eine ganze Form, Stufe 1 liegt eng um den Charakter, jede weitere layerGap weiter außen
	// (innen bliebe nur eine Zielscheibe, die Säulen lägen im Charakter). Die äußerste Schicht muss samt Glühen in den
	// 256er Anker passen.
	const layerGap = 16.0
	out := func(k int) float64 { return float64(k-1) * layerGap }
	ringLayers := layerPaths(func(k int) [][]auraSpot {
		return arms(func(side float64) func(t float64) pt { return ring(46+out(k), side) })
	})
	capLayers := layerPaths(func(k int) [][]auraSpot {
		return arms(func(side float64) func(t float64) pt { return capsule(38+out(k), side) })
	})
	// Bögen: Stufe 1 knapp über dem Kopf, weitere darüber
	topLayers := layerPaths(func(k int) [][]auraSpot {
		return [][]auraSpot{samplePath(top(24-out(k)*0.75), topMid)}
	})
	sideLayers := layerPaths(func(k int) [][]auraSpot {
		return arms(func(side float64) func(t float64) pt { return sideCol(42+out(k), side) })
	})
	return []auraShape{
		{"Ring", "Kreis", ringPaths, mirrored(ringPaths), "", 0},
		{"Capsule", "Kapsel", capPaths, mirrored(capPaths), "", 0},
		{"Top", "Oben", topPaths, mirrored(topPaths), "", 0},
		{"Sides", "Seiten", sidePaths, mirrored(sidePaths), "", 0},
		{"RingLayers", "Ringe", ringPaths, layered(ringLayers), "Ring", layerGap},
		{"CapsuleLayers", "Kapseln", capPaths, layered(capLayers), "Capsule", layerGap},
		{"TopLayers", "Bögen", topPaths, layered(topLayers), "Top", layerGap},
		{"SideLayers", "Säulen", sidePaths, layered(sideLayers), "Sides", layerGap},
	}
}

// auraStyle: piece zeichnet Stufe k (1..5) auf eine Teilstrecke, max den Abschluss auf eine ganze Strecke
type auraStyle struct {
	theme, name string
	palette     auraPalette
	piece       func(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int)
	max         func(c *auraCanvas, r *rand.Rand, path []auraSpot)
}

// auraStyleSets: alle Stile, je Schadensart fünf (Dateien aura_styles_<art>.go tragen sich hier ein)
var auraStyleSets = map[string]func() []auraStyle{}

// auraStyleOrder: Reihenfolge der Schadensarten in der Ausgabe
var auraStyleOrder = []string{"Lightning", "Fire", "Frost", "Arcane", "Nature", "Holy", "Shadow", "Fel", "Blood", "Lunar"}

// renderStep: Stufe k (1..5, 6 = Max) eines Stils auf einer Form; arms = Anzahl Arme (Pfade), die gezeichnet werden
// (Export: nur der rechte Arm, Lua spiegelt ihn)
func renderStep(st auraStyle, sh auraShape, k int, seed int64, arms int) *image.NRGBA {
	c := &auraCanvas{gap: sh.layerGap}
	r := rand.New(rand.NewSource(seed))
	if k <= auraSteps {
		segs := sh.segments(k, arms)
		for _, seg := range segs {
			if len(seg) > 1 {
				st.piece(c, r, seg, k)
			}
		}
		if sh.layerGap > 0 {
			c.mask = layerMask(segs, sh.layerGap)
		}
	} else {
		for _, p := range sh.paths[:arms] {
			st.max(c, r, p)
			maxCrown(c, p, -maxCrownInset*float64(2-len(sh.paths)))
		}
	}
	return c.image(st.palette)
}

// auraSeedOf: fester Seed je Stil (Zeile), Form und Stufe; Vorschau und Export nutzen denselben
func auraSeedOf(style, shape, k int) int64 { return int64(style*100 + shape*10 + k) }

// Vorschau-Spalten je Form: Stufe 2, Stufe 5, Max (auf Stufe 5)
var auraStyleColumns = []int{2, 5, 6}

func runAuraStyles(dir string) error {
	shapes := auraShapes()
	for _, theme := range auraStyleOrder {
		set, ok := auraStyleSets[theme]
		if !ok {
			continue
		}
		styles := set()
		cols := len(shapes) * len(auraStyleColumns)
		out := image.NewNRGBA(image.Rect(0, 0, auraSize*cols, auraSize*len(styles)))
		for row, st := range styles {
			for si, sh := range shapes {
				steps := make([]*image.NRGBA, auraSteps+2)
				for k := 1; k <= auraSteps+1; k++ {
					steps[k] = renderStep(st, sh, k, auraSeedOf(row, si, k), len(sh.paths))
				}
				for ci, upTo := range auraStyleColumns {
					col := si*len(auraStyleColumns) + ci
					cell := image.Rect(col*auraSize, row*auraSize, (col+1)*auraSize, (row+1)*auraSize)
					drawPreviewBackground(out, cell.Min.X, cell.Min.Y)
					for k := 1; k <= upTo && k <= auraSteps+1; k++ {
						addImage(out, cell, steps[k])
					}
				}
			}
		}
		path := filepath.Join(dir, theme+".png")
		if err := writeFile(path, func(f *os.File) error { return png.Encode(f, out) }); err != nil {
			return err
		}
		fmt.Println("Stil-Vorschläge:", path)
	}
	return nil
}

func addImage(out *image.NRGBA, cell image.Rectangle, img *image.NRGBA) {
	for y := 0; y < auraSize; y++ {
		for x := 0; x < auraSize; x++ {
			addPixel(out, cell.Min.X+x, cell.Min.Y+y, img.NRGBAAt(x, y))
		}
	}
}

// --- Bausteine für Stile ---

// along: Punkte der Teilstrecke, um d(t) nach außen versetzt (t = 0..1 innerhalb der Teilstrecke)
func along(seg []auraSpot, d func(i int, t float64) float64) []pt {
	pts := make([]pt, len(seg))
	for i, s := range seg {
		pts[i] = s.out(d(i, float64(i)/float64(len(seg)-1)), 0)
	}
	return pts
}

// midSpot: Mitte der Teilstrecke
func midSpot(seg []auraSpot) auraSpot { return seg[len(seg)/2] }

// polyAt: Punkte (lokal, x rechts / y oben = außen) um Spot s gedreht (upright: aufrecht statt zur Normale)
func polyAt(s auraSpot, local []pt, scale float64, upright bool) []pt {
	n := s.n
	if upright {
		n = -math.Pi / 2
	}
	tan := n + math.Pi/2
	out := make([]pt, len(local))
	for i, q := range local {
		out[i] = pt{s.p.x + (math.Cos(tan)*q.x+math.Cos(n)*q.y)*scale, s.p.y + (math.Sin(tan)*q.x+math.Sin(n)*q.y)*scale}
	}
	return out
}

// growth: Stücke werden mit der Stufe größer (Stufe 1 = 0.7, Stufe 5 = 1.1)
func growth(k int) float64 { return 0.6 + 0.1*float64(k) }

// runAuraAtlas schreibt je Schadensart ein Atlas-PNG ohne Hintergrund (`-aura-atlas Ordner`) für die animierte
// Vorschau: Zeile = Stil*Formen + Form, Spalte = Stufe 1..5 und Max, jede Zelle eine einzelne Schicht (256x256).
func runAuraAtlas(dir string) error {
	shapes := auraShapes()
	for _, theme := range auraStyleOrder {
		set, ok := auraStyleSets[theme]
		if !ok {
			continue
		}
		styles := set()
		out := image.NewNRGBA(image.Rect(0, 0, auraSize*(auraSteps+1), auraSize*len(styles)*len(shapes)))
		for row, st := range styles {
			for si, sh := range shapes {
				for k := 1; k <= auraSteps+1; k++ {
					img := renderStep(st, sh, k, auraSeedOf(row, si, k), len(sh.paths))
					x0, y0 := (k-1)*auraSize, (row*len(shapes)+si)*auraSize
					for y := 0; y < auraSize; y++ {
						for x := 0; x < auraSize; x++ {
							out.SetNRGBA(x0+x, y0+y, img.NRGBAAt(x, y))
						}
					}
				}
			}
		}
		path := filepath.Join(dir, theme+".png")
		if err := writeFile(path, func(f *os.File) error { return png.Encode(f, out) }); err != nil {
			return err
		}
	}
	return nil
}

// sgn: -1 für gerade, +1 für ungerade Nummern (abwechselnde Seiten)
func sgn(slot int) float64 { return float64(slot%2)*2 - 1 }

// taper2: dick am Anfang, spitz am Ende (Blitz, Strahlen)
func taper2(w float64) func(float64) float64 {
	return func(t float64) float64 { return w * (1 - 0.8*t) }
}

// Maske einer Schicht: volle Deckkraft bis auraLayerCore*gap Abstand vom Schicht-Pfad, bei auraLayerEdge*gap aus. Ohne
// sie reichen Zacken, Strahlen und Glühen in die Nachbarschichten, und fünf Schichten übereinander (Blend-Modus ADD)
// verschmelzen zu einer weißen Fläche; mit ihr bleibt zwischen den Schichten eine dunkle Fuge.
const (
	auraLayerCore = 0.3
	auraLayerEdge = 0.5
)

func layerMask(segs [][]auraSpot, gap float64) []float64 {
	mask := make([]float64, auraSize*auraSize)
	reach := auraLayerEdge * gap
	for _, seg := range segs {
		for _, s := range seg {
			x0, x1 := max(0, int(s.p.x-reach)), min(auraSize-1, int(s.p.x+reach)+1)
			y0, y1 := max(0, int(s.p.y-reach)), min(auraSize-1, int(s.p.y+reach)+1)
			for y := y0; y <= y1; y++ {
				for x := x0; x <= x1; x++ {
					d := math.Hypot(float64(x)+0.5-s.p.x, float64(y)+0.5-s.p.y)
					v := smooth01((reach - d) / (reach - auraLayerCore*gap))
					mask[y*auraSize+x] = math.Max(mask[y*auraSize+x], v)
				}
			}
		}
	}
	return mask
}

// Max-Krone (LT-777, überarbeitet LT-778): jedes Max-Bild bekommt zusätzlich zum Stil einen schmalen hellen Rand um den
// Pfad und Vierzack-Sterne darüber. Kein breites Band: bei ADD sättigt es und löscht das Motiv aus; die Lücken zwischen den
// Stücken müssen auch bei 48 px sichtbar bleiben (TestAuraMaxAddsLight: mindestens +40 % Licht gegenüber den Stufen 1..5)
const (
	maxCrownWidth = 3.0  // Halbbreite des Rands (heller Kern höchstens 4 px)
	maxCrownInset = 18.0 // Bögen mit nur einem Arm (Top): Rand nach innen versetzt, oben ist der Anker voll
	maxCrownInten = 0.5
	maxCrownEvery = 16 // Abstand der Sterne in Pfadpunkten
	maxCrownRay   = 14.0
)

func maxCrown(c *auraCanvas, path []auraSpot, inset float64) {
	c.stroke(along(path, func(int, float64) float64 { return inset }), constW(maxCrownWidth), maxCrownWidth, maxCrownInten, 0.3)
	for i := maxCrownEvery / 2; i < len(path); i += maxCrownEvery {
		p := path[i].out(0, 0)
		c.stroke([]pt{{p.x - maxCrownRay, p.y}, {p.x + maxCrownRay, p.y}}, taper(1.8), 1.8, 1, 1)
		c.stroke([]pt{{p.x, p.y - maxCrownRay}, {p.x, p.y + maxCrownRay}}, taper(1.8), 1.8, 1, 1)
		c.dot(p, 2.5, 1)
	}
}
