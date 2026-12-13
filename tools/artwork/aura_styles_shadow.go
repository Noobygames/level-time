package main

import (
	"math"
	"math/rand"
)

// Schatten: fünf Stile (Rauchranken, Leere Augen, Schattentropfen, Tentakel, Dunkle Runen)
func init() {
	smoke := auraPalette{rgb{0.3, 0.1, 0.5}, rgb{0.55, 0.3, 0.8}, rgb{0.85, 0.7, 1}}
	eye := auraPalette{rgb{0.4, 0.1, 0.6}, rgb{0.75, 0.35, 0.95}, rgb{1, 0.85, 1}}
	drip := auraPalette{rgb{0.25, 0.08, 0.45}, rgb{0.5, 0.25, 0.75}, rgb{0.9, 0.75, 1}}
	rune := auraPalette{rgb{0.45, 0.15, 0.7}, rgb{0.8, 0.45, 1}, rgb{1, 0.9, 1}}
	auraStyleSets["Shadow"] = func() []auraStyle {
		return []auraStyle{
			{"Shadow", "Rauchranken", smoke, shadowSmokePiece, shadowSmokeMax},
			{"Shadow", "Leere Augen", eye, shadowEyePiece, shadowEyeMax},
			{"Shadow", "Schattentropfen", drip, shadowDripPiece, shadowDripMax},
			{"Shadow", "Tentakel", smoke, shadowTentaclePiece, shadowTentacleMax},
			{"Shadow", "Dunkle Runen", rune, shadowRunePiece, shadowRuneMax},
		}
	}
}

// shadowCurl: geschwungene Kurve von p, Startrichtung a, rollt sich mit der Drehung turn pro Schritt ein
func shadowCurl(p pt, a, step, turn float64, n int) []pt {
	pts := []pt{p}
	for j := 0; j < n; j++ {
		a += turn
		p = pt{p.x + math.Cos(a)*step, p.y + math.Sin(a)*step}
		pts = append(pts, p)
	}
	return pts
}

// 1 Rauchranken: breite, weiche Rauchfahnen steigen auf und krümmen sich, ohne harten Kern
func shadowSmokePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		pts := shadowCurl(s.p, s.n, 3.2*growth(k), sgn(j+k)*0.09, 10)
		c.stroke(pts, func(t float64) float64 { return 11 * math.Sin(math.Pi*math.Pow(t, 0.6)) }, 11, 0.5, 0.2)
	}
}

func shadowSmokeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(i int, t float64) float64 { return 3 * math.Sin(float64(i)*0.3) }), constW(18), 18, 0.14, 0)
}

// 2 Leere Augen: mandelförmige Augen mit leuchtender Pupille, radial nach außen blickend; je Stufe eines, wächst
func shadowEyePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	sc := growth(k) * 1.2
	p := s.out(8*sc, 0)
	upper := polyAt(auraSpot{p: p, n: s.tangent() - math.Pi/2}, []pt{{-10, 0}, {-5, 4}, {0, 5}, {5, 4}, {10, 0}}, sc, false)
	lower := polyAt(auraSpot{p: p, n: s.tangent() - math.Pi/2}, []pt{{-10, 0}, {-5, -4}, {0, -5}, {5, -4}, {10, 0}}, sc, false)
	c.dot(p, 13*sc, 0.15)
	c.stroke(upper, constW(1.8), 2, 0.85, 1)
	c.stroke(lower, constW(1.8), 2, 0.85, 1)
	c.dot(p, 3*sc, 1)
}

func shadowEyeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 20 { // kleine Orbs zwischen den Augen
		c.dot(path[i].out(22, 0), 2.2, 0.9)
		c.dot(path[i].out(22, 0), 6, 0.15)
	}
}

// 3 Schattentropfen: Schattenlinie, an der Tropfen immer nach unten laufen (Schwerkraft statt Normale)
func shadowDripPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, func(int, float64) float64 { return 0 }), taper(7), 7, 0.45, 0.3)
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		l := (8 + 10*float64((j+k)%3)) * growth(k)
		end := pt{s.p.x, s.p.y + l}
		c.stroke([]pt{s.p, end}, func(t float64) float64 { return 3.2 * (1 - 0.7*t) }, 3.2, 0.75, 0.5)
		c.dot(pt{end.x, end.y + 3}, 2.6, 0.95)
	}
}

func shadowDripMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 12; i < len(path); i += 20 { // fallende Einzeltropfen darunter
		p := path[i].p
		c.dot(pt{p.x, p.y + 24 + r.Float64()*10}, 1.8, 0.8)
	}
}

// 4 Tentakel: zwei radiale Arme je Stufe, rollen sich an der Spitze ein, Saugnapf-Punkte
func shadowTentaclePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		dir := sgn(j + k)
		pts := shadowCurl(s.p, s.n-dir*0.4, 3*growth(k), dir*0.2, 9)
		c.stroke(pts, func(t float64) float64 { return 6 * (1 - 0.85*t) }, 6, 0.6, 0.5)
		for b := 2; b < 8; b += 2 {
			c.dot(pts[b], 0.9, 0.95)
		}
	}
}

func shadowTentacleMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 25 {
		s := path[i]
		c.stroke(shadowCurl(s.out(4, 0), s.n, 3, 0.35*sgn(i/25), 8), taper2(2), 2, 0.8, 1)
	}
}

// 5 Dunkle Runen: aufrechte eckige Zeichen in einem Ring, ein Zeichen je Stufe (jede Stufe ein anderes Glyph)
var shadowGlyphs = [][]pt{
	{{-5, 8}, {0, -8}, {5, 8}, {-6, -2}, {6, -2}},
	{{-6, -8}, {-6, 8}, {6, -8}, {6, 8}},
	{{0, -9}, {0, 9}, {-6, 3}, {0, -3}, {6, 3}},
	{{-6, 8}, {-6, -8}, {6, 8}, {6, -8}, {-6, 0}, {6, 0}},
	{{-6, 0}, {0, 9}, {6, 0}, {0, -9}, {-6, 0}},
}

func shadowRunePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	c.dot(s.p, 15, 0.18)
	g := polyAt(auraSpot{p: s.p}, shadowGlyphs[k-1], 1.1, true)
	c.stroke(g, constW(2.2), 2.4, 1, 1)
	c.dot(pt{s.p.x, s.p.y - 15}, 1.4, 0.7)
	c.dot(pt{s.p.x, s.p.y + 15}, 1.4, 0.7)
}

func shadowRuneMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(1.2), 1.2, 0.7, 1)
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(16), 16, 0.12, 0)
}
