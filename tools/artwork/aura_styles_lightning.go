package main

import (
	"math"
	"math/rand"
)

// Blitz: fünf Stile (Kettenblitz, Kugelblitz, Zackenkrone, Totem-Runen, Sturmband)
func init() {
	pal := auraPalette{rgb{0.25, 0.45, 1}, rgb{0.55, 0.75, 1}, rgb{1, 1, 1}}
	teal := auraPalette{rgb{0.1, 0.6, 0.9}, rgb{0.45, 0.95, 1}, rgb{0.95, 1, 1}}
	violet := auraPalette{rgb{0.45, 0.3, 1}, rgb{0.7, 0.6, 1}, rgb{1, 0.97, 1}}
	auraStyleSets["Lightning"] = func() []auraStyle {
		return []auraStyle{
			{"Lightning", "Kettenblitz", pal, chainPiece, chainMax},
			{"Lightning", "Kugelblitz", teal, orbPiece, orbMax},
			{"Lightning", "Zackenkrone", pal, spikePiece, spikeMax},
			{"Lightning", "Totem-Runen", violet, runePiece, runeMax},
			{"Lightning", "Sturmband", teal, stormPiece, stormMax},
		}
	}
}

// 1 Kettenblitz: ein durchgehender gezackter Blitz läuft entlang der Form, jede Stufe ein Glied mit Funken an den Enden
func chainPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pts := coarse(along(seg, jagged(r, 7, 4)), 4)
	c.stroke(pts, constW(10), 10, 0.28, 0)
	c.stroke(pts, constW(2.6), 3, 1, 1)
	c.dot(pts[0], 3, 0.9)
	c.dot(pts[len(pts)-1], 3, 0.9)
}

func chainMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for pass := 0; pass < 2; pass++ {
		pts := coarse(along(path, jagged(r, 9, 6)), 6)
		c.stroke(pts, constW(1.6), 2, 0.8, 1)
	}
	for i := 0; i < len(path); i += 25 {
		c.stroke(coarse(along(path[i:min(i+12, len(path))], jagged(r, 1, 1)), 3), constW(1), 1, 0, 0)
		c.dot(path[i].out(10+r.Float64()*6, 0), 2, 0.7)
	}
}

// 2 Kugelblitz: je Stufe eine knisternde Kugel, die mit der Stufe größer wird
func orbPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	rad := 5 + 1.6*float64(k)
	c.dot(s.p, rad*1.8, 0.25)
	c.dot(s.p, rad, 1)
	for i := 0; i < 5; i++ { // Knistern
		a := r.Float64() * 2 * math.Pi
		p := s.p
		pts := []pt{p}
		for j := 0; j < 3; j++ {
			a += (r.Float64() - 0.5) * 1.2
			p = pt{p.x + math.Cos(a)*rad*0.55, p.y + math.Sin(a)*rad*0.55}
			pts = append(pts, p)
		}
		c.stroke(pts, taper2(1.6), 2, 0.8, 1)
	}
}

func orbMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	pts := coarse(along(path, jagged(r, 4, 3)), 3)
	c.stroke(pts, constW(1.4), 2, 0.7, 1)
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(14), 14, 0.12, 0)
}

// 3 Zackenkrone: je Stufe drei verzweigte Blitze, die nach außen schießen
func spikePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		l := (18 + 8*r.Float64()) * growth(k)
		p, a := s.p, s.n
		pts := []pt{p}
		for i := 0; i < 4; i++ {
			p = pt{p.x + math.Cos(a+(r.Float64()-0.5)*0.9)*l/4, p.y + math.Sin(a+(r.Float64()-0.5)*0.9)*l/4}
			pts = append(pts, p)
		}
		c.stroke(pts, constW(7), 7, 0.25, 0)
		c.stroke(pts, taper2(2.8), 3, 1, 1)
		fork := pts[2]
		c.stroke(ray(fork, a+sgn(j)*0.7, l*0.35), taper2(1.8), 2, 0.9, 1)
	}
}

func spikeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	zero := func(int, float64) float64 { return -3 }
	c.stroke(along(path, zero), constW(12), 12, 0.2, 0)
	c.stroke(along(path, zero), constW(2), 2, 0.8, 1)
}

// 4 Totem-Runen: aufrechte Blitz-Rune in einer Raute, je Stufe eine
var runeFrame = []pt{{0, 13}, {10, 0}, {0, -13}, {-10, 0}, {0, 13}}
var runeBolt = []pt{{2, 9}, {-3, 1}, {3, 1}, {-2, -9}}

func runePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	sc := 1.1
	c.dot(s.p, 14, 0.18)
	c.stroke(polyAt(s, runeFrame, sc, true), constW(2), 2, 0.8, 0.8)
	c.stroke(polyAt(s, runeBolt, sc, true), constW(2.6), 3, 1, 1)
}

func runeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 10 {
		c.dot(path[i].out(0, 0), 1.4, 0.5)
	}
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(16), 16, 0.12, 0)
}

// 5 Sturmband: breites, weiches Band mit vielen feinen Fäden darin
func stormPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, func(int, float64) float64 { return 0 }), taper(13), 13, 0.3, 0)
	for f := 0; f < 4; f++ {
		off := (r.Float64() - 0.5) * 10
		pts := coarse(along(seg, func(i int, t float64) float64 { return off + (r.Float64()-0.5)*8*math.Sin(math.Pi*t) }), 3)
		c.stroke(pts, constW(1), 1.2, 0.6, 1)
	}
}

func stormMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 6; i < len(path); i += 16 {
		s := path[i]
		l := 10 + r.Float64()*10
		c.stroke(ray(s.out(6, 0), s.n+(r.Float64()-0.5)*0.4, l), taper2(2), 2, 0.9, 1)
	}
}
