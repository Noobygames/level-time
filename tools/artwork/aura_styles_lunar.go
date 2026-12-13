package main

import (
	"math"
	"math/rand"
)

// Mond (Lunar): fünf Stile (Mondphasen, Sternschnuppen, Sternbild, Silberhalo, Sternblüte)
func init() {
	pal := auraPalette{rgb{0.35, 0.5, 0.95}, rgb{0.8, 0.85, 1}, rgb{1, 0.97, 0.8}}
	silver := auraPalette{rgb{0.45, 0.55, 0.8}, rgb{0.85, 0.9, 1}, rgb{1, 1, 1}}
	indigo := auraPalette{rgb{0.25, 0.3, 0.85}, rgb{0.6, 0.7, 1}, rgb{0.95, 0.95, 1}}
	auraStyleSets["Lunar"] = func() []auraStyle {
		return []auraStyle{
			{"Lunar", "Mondphasen", pal, lunarMoonPiece, lunarMoonMax},
			{"Lunar", "Sternschnuppen", silver, lunarFallPiece, lunarFallMax},
			{"Lunar", "Sternbild", indigo, lunarConstPiece, lunarConstMax},
			{"Lunar", "Silberhalo", silver, lunarHaloPiece, lunarHaloMax},
			{"Lunar", "Sternblüte", pal, lunarBloomPiece, lunarBloomMax},
		}
	}
}

func lunarZero(int, float64) float64 { return 0 }

// lunarStar: vierzackiger Stern
func lunarStar(c *auraCanvas, p pt, rad, inten float64) {
	c.stroke([]pt{{p.x - rad, p.y}, {p.x + rad, p.y}}, taper(1.5), 1.6, inten, 1)
	c.stroke([]pt{{p.x, p.y - rad}, {p.x, p.y + rad}}, taper(1.5), 1.6, inten, 1)
	c.dot(p, rad*0.3, inten)
}

// 1 Mondphasen: je Stufe ein Mond, der sich füllt: Sichel (Stufe 1) bis Vollmond (Stufe 5)
func lunarMoonPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	rad := 8 + 1.2*float64(k)
	d := 2 * rad * float64(k) / auraSteps // Versatz des Schattenkreises
	c.dot(s.p, rad*1.3, 0.05)
	c.stroke(felRing(s.p, rad, 28), constW(0.8), 1, 0.35, 0.5)
	for dy := -rad + 0.6; dy < rad; dy += 1.5 {
		hw := math.Sqrt(rad*rad - dy*dy)
		x0 := math.Max(-hw, -d+hw)
		if x0 < hw-0.3 {
			c.stroke([]pt{{s.p.x + x0, s.p.y + dy}, {s.p.x + hw, s.p.y + dy}}, constW(0.9), 1, 0.45, 0.4)
		}
	}
}

func lunarMoonMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, lunarZero), constW(14), 14, 0.1, 0)
	for i := 6; i < len(path); i += 22 {
		lunarStar(c, path[i].out(14+r.Float64()*4, 0), 3, 0.8)
	}
}

// 2 Sternschnuppen: schräg fallende Streifen mit hellem Kopf, drei je Stufe, länger mit der Stufe
func lunarFallPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		head := s.out(r.Float64()*8-2, 0)
		a := -math.Pi/2 + 0.55
		l := (14 + 8*r.Float64()) * growth(k)
		tail := pt{head.x + math.Cos(a)*l, head.y + math.Sin(a)*l}
		c.stroke([]pt{head, tail}, taper2(4), 4, 0.3, 0)
		c.stroke([]pt{head, tail}, taper2(1.8), 2, 1, 1)
		c.dot(head, 2.2, 1)
	}
}

func lunarFallMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 3; i < len(path); i += 10 {
		s := path[i]
		c.dot(s.out(6+r.Float64()*14, 0), 0.9+r.Float64()*0.8, 0.5+r.Float64()*0.5)
	}
}

// 3 Sternbild: Sterne verschiedener Größe, mit dünnen Linien verbunden (Enden jeder Stufe teilen sich einen Stern)
func lunarConstPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pos := []float64{0, 0.3 + 0.1*r.Float64(), 0.65 + 0.1*r.Float64(), 1}
	var stars []pt
	for _, f := range pos {
		s := seg[int(f*float64(len(seg)-1))]
		stars = append(stars, s.out(8+6*math.Sin(s.t*53), 0)) // aus t abgeleitet, damit Nachbarstufen sich treffen
	}
	c.stroke(stars, constW(0.9), 1.1, 0.6, 1)
	for i, p := range stars {
		lunarStar(c, p, 2.5+1.2*float64(i%3)+0.3*float64(k), 0.9)
	}
}

func lunarConstMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < 30; i++ {
		s := path[r.Intn(len(path))]
		c.dot(s.out(r.Float64()*30-6, 0), 0.8, 0.6)
	}
	c.stroke(along(path, lunarZero), constW(16), 16, 0.08, 0)
}

// 4 Silberhalo: weiches, wachsendes Band mit einem hellen Kern, zwei Funken je Stufe
func lunarHaloPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	c.stroke(along(seg, lunarZero), constW(12+1.5*float64(k)), 20, 0.22, 0)
	c.stroke(along(seg, lunarZero), constW(2+1.2*float64(k)), 8, 0.5, 1)
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		c.dot(s.out(8+r.Float64()*6, 0), 1.2, 0.9)
	}
}

func lunarHaloMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, lunarZero), constW(24), 24, 0.1, 0)
	for i := 12; i < len(path); i += 40 {
		lunarStar(c, path[i].out(0, 0), 5, 0.9)
	}
}

// 5 Sternblüte: je Stufe ein achtstrahliger Stern zur Normalen gedreht, wächst mit der Stufe
func lunarBloomPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	sc := growth(k)
	c.dot(s.p, 12*sc, 0.2)
	for i := 0; i < 8; i++ {
		l := 22.0
		if i%2 == 1 {
			l = 12
		}
		c.stroke(ray(s.p, s.n+float64(i)*math.Pi/4, l*sc), taper2(2), 2, 0.9, 1)
	}
	c.dot(s.p, 3, 1)
}

func lunarBloomMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 0; i < len(path); i += 8 {
		c.dot(path[i].out(0, 0), 1, 0.5)
	}
	c.stroke(along(path, lunarZero), constW(12), 12, 0.1, 0)
}
