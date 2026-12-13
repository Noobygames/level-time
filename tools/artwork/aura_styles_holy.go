package main

import (
	"math"
	"math/rand"
)

// Heilig: fünf Stile (Strahlenkranz, Heiligenschein, Kreuzsiegel, Federschwingen, Lichtsäulen)
func init() {
	gold := auraPalette{rgb{0.9, 0.65, 0.2}, rgb{1, 0.88, 0.5}, rgb{1, 1, 0.95}}
	pale := auraPalette{rgb{0.95, 0.8, 0.4}, rgb{1, 0.95, 0.7}, rgb{1, 1, 1}}
	sky := auraPalette{rgb{0.55, 0.65, 0.95}, rgb{0.85, 0.92, 1}, rgb{1, 1, 1}}
	auraStyleSets["Holy"] = func() []auraStyle {
		return []auraStyle{
			{"Holy", "Strahlenkranz", gold, holyRayPiece, holyRayMax},
			{"Holy", "Heiligenschein", pale, holyHaloPiece, holyHaloMax},
			{"Holy", "Kreuzsiegel", gold, holySealPiece, holySealMax},
			{"Holy", "Federschwingen", sky, holyFeatherPiece, holyFeatherMax},
			{"Holy", "Lichtsäulen", pale, holyPillarPiece, holyPillarMax},
		}
	}
}

// holyStar: vierzackiger Funkelstern
func holyStar(c *auraCanvas, p pt, r, inten float64) {
	c.stroke([]pt{{p.x - r, p.y}, {p.x + r, p.y}}, taper2(r*0.3), r*0.3, inten, 1)
	c.stroke([]pt{{p.x, p.y - r}, {p.x, p.y + r}}, taper2(r*0.3), r*0.3, inten, 1)
	c.dot(p, r*0.35, inten)
}

// 1 Strahlenkranz: Sonnenstrahlen radial nach außen, lang und kurz im Wechsel, je Stufe fünf
func holyRayPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 5; j++ {
		s := seg[(len(seg)-1)*j/4]
		l := (12 + 12*float64(j%2)) * growth(k)
		c.stroke(ray(s.out(-2, 0), s.n, l), func(t float64) float64 { return 5 * (1 - 0.9*t) }, 5, 0.85, 1)
	}
}

func holyRayMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 25 {
		holyStar(c, path[i].out(30, 0), 5, 0.9)
	}
	c.stroke(along(path, func(int, float64) float64 { return -2 }), constW(10), 10, 0.15, 0)
}

// 2 Heiligenschein: durchgehendes Doppelband (zwei feine Linien mit weichem Glanz dazwischen), Perlen auf der Außenlinie
func holyHaloPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, func(int, float64) float64 { return 0 }), taper(14), 14, 0.22, 0)
	c.stroke(along(seg, func(int, float64) float64 { return -5 }), constW(1.5), 1.5, 0.9, 1)
	c.stroke(along(seg, func(int, float64) float64 { return 5 }), constW(1.5), 1.5, 0.9, 1)
	for j := 1; j < 4; j++ {
		c.dot(seg[(len(seg)-1)*j/4].out(5, 0), 2, 1)
	}
}

func holyHaloMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(20), 20, 0.18, 0)
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(2), 2, 0.9, 1)
}

// 3 Kreuzsiegel: aufrechtes Kreuz in einem Ring, ein Siegel je Stufe, wächst mit der Stufe
var holyCross = [][]pt{{{0, -9}, {0, 9}}, {{-6, 3}, {6, 3}}}

func holySealPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	sc := growth(k) * 1.1
	c.dot(s.p, 16*sc, 0.16)
	var ring []pt
	for a := 0.0; a <= 2*math.Pi+0.01; a += 0.4 {
		ring = append(ring, pt{s.p.x + math.Cos(a)*11*sc, s.p.y + math.Sin(a)*11*sc})
	}
	c.stroke(ring, constW(1.4), 1.4, 0.8, 1)
	for _, l := range holyCross {
		c.stroke(polyAt(auraSpot{p: s.p}, l, sc, true), constW(2.6), 3, 1, 1)
	}
}

func holySealMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 6 { // gestrichelte Verbindungslinie
		c.dot(path[i].p, 1.1, 0.6)
	}
}

// 4 Federschwingen: sich überlappende Federn tangential entlang der Form, leicht nach außen gespreizt
func holyFeatherPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		a := s.tangent() - 0.35
		base := s.out(float64(j)*3-3, -10)
		l := 26 * growth(k)
		c.stroke(ray(base, a, l), taper(8), 8, 0.5, 0.5)
		c.stroke(ray(base, a, l), constW(1), 1, 0.9, 1)
		for b := 1; b < 5; b++ { // Fahnen
			q := pt{base.x + math.Cos(a)*l*float64(b)/5, base.y + math.Sin(a)*l*float64(b)/5}
			c.stroke(ray(q, a-0.9, l*0.2), taper2(1), 1, 0.6, 1)
			c.stroke(ray(q, a+0.9, l*0.2), taper2(1), 1, 0.6, 1)
		}
	}
}

func holyFeatherMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 5; i < len(path); i += 20 { // schwebende Flaumfedern
		holyStar(c, path[i].out(18+r.Float64()*6, 0), 2.5, 0.8)
	}
}

// 5 Lichtsäulen: senkrechte Lichtbahnen steigen auf (immer nach oben), Funken an der Spitze, mehrere je Stufe
func holyPillarPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		h := (12 + 8*float64((j+k)%3)) * growth(k)
		top := pt{s.p.x, s.p.y - h}
		c.stroke([]pt{s.p, top}, func(t float64) float64 { return 4.5 * (1 - 0.8*t) }, 4.5, 0.55, 0.9)
		c.dot(pt{top.x, top.y - 4}, 1.6, 0.9)
	}
}

func holyPillarMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 4; i < len(path); i += 14 {
		p := path[i].p
		c.dot(pt{p.x + (r.Float64()-0.5)*8, p.y - 24 - r.Float64()*14}, 1.2+r.Float64(), 0.8)
	}
}
