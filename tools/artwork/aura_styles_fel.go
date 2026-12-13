package main

import (
	"math"
	"math/rand"
)

// Teufel (Fel): fünf Stile (Teufelsflammen, Siegelpunkte, Teufelsketten, Brennende Augen, Risse)
func init() {
	pal := auraPalette{rgb{0.05, 0.5, 0.1}, rgb{0.3, 1, 0.2}, rgb{0.9, 1, 0.65}}
	deep := auraPalette{rgb{0.03, 0.4, 0.12}, rgb{0.15, 0.9, 0.35}, rgb{0.85, 1, 0.85}}
	lime := auraPalette{rgb{0.2, 0.55, 0.05}, rgb{0.65, 1, 0.1}, rgb{1, 1, 0.7}}
	auraStyleSets["Fel"] = func() []auraStyle {
		return []auraStyle{
			{"Fel", "Teufelsflammen", pal, felFlamePiece, felFlameMax},
			{"Fel", "Siegelpunkte", deep, felSigilPiece, felSigilMax},
			{"Fel", "Teufelsketten", pal, felChainPiece, felChainMax},
			{"Fel", "Brennende Augen", lime, felEyePiece, felEyeMax},
			{"Fel", "Risse", deep, felCrackPiece, felCrackMax},
		}
	}
}

// felRing: Kreis als Linienzug
func felRing(p pt, rad float64, n int) []pt {
	pts := make([]pt, n+1)
	for i := range pts {
		a := 2 * math.Pi * float64(i) / float64(n)
		pts[i] = pt{p.x + math.Cos(a)*rad, p.y + math.Sin(a)*rad}
	}
	return pts
}

func felZero(int, float64) float64 { return 0 }

// 1 Teufelsflammen: aufrechte, züngelnde Flammen (unabhängig von der Pfadrichtung), je Stufe drei, mit der Stufe höher
func felFlamePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		h := (20 + 12*r.Float64()) * growth(k)
		ph := r.Float64() * 6
		pts := make([]pt, 9)
		for i := range pts {
			t := float64(i) / 8
			pts[i] = pt{s.p.x + math.Sin(t*5+ph)*3.5*t, s.p.y - h*t}
		}
		c.stroke(pts, taper2(9), 9, 0.3, 0)
		c.stroke(pts, taper2(4), 4, 1, 1)
		c.dot(pts[len(pts)-1], 1.6, 0.8)
	}
}

func felFlameMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, felZero), constW(8), 8, 0.14, 0)
	for i := 4; i < len(path); i += 9 { // aufsteigende Funken
		c.dot(pt{path[i].p.x + (r.Float64()-0.5)*8, path[i].p.y - 8 - r.Float64()*14}, 1.3, 0.85)
	}
}

// 2 Siegelpunkte: je Stufe ein Dämonensiegel (Ring mit Pentagramm), mit der Stufe größer, zur Normalen gedreht
func felSigilPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	rad := 8 + 1.6*float64(k)
	c.dot(s.p, rad*1.9, 0.2)
	c.stroke(felRing(s.p, rad, 24), constW(1.2), 1.4, 0.8, 0.8)
	star := make([]pt, 6)
	for i := range star {
		a := s.n + 2*math.Pi*float64(i*2%5)/5
		star[i] = pt{s.p.x + math.Cos(a)*rad, s.p.y + math.Sin(a)*rad}
	}
	star[5] = star[0]
	c.stroke(star, constW(1.3), 1.5, 1, 1)
}

func felSigilMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, felZero), constW(1.3), 1.5, 0.55, 1)
	for i := 0; i < len(path); i += 20 {
		c.dot(path[i].p, 2, 0.8)
	}
}

// 3 Teufelsketten: eine durchgehende Kette aus abwechselnd flachen und hochkant stehenden Gliedern
func felChainPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for i, link := 3, 0; i < len(seg); i, link = i+7, link+1 {
		s := seg[i]
		if link%2 == 0 { // flaches Glied: Ellipse entlang der Strecke
			ell := make([]pt, 17)
			for j := range ell {
				a := 2 * math.Pi * float64(j) / 16
				ell[j] = pt{math.Cos(a) * 6.5, math.Sin(a) * 3.2}
			}
			c.stroke(polyAt(s, ell, 1, false), constW(1.6), 1.8, 1, 0.9)
		} else { // Glied von der Seite: kurzer dicker Strich quer zur Strecke
			c.stroke(polyAt(s, []pt{{0, -4}, {0, 4}}, 1, false), constW(2.4), 2.6, 1, 0.9)
		}
	}
	c.stroke(along(seg, felZero), constW(7), 7, 0.1, 0)
}

func felChainMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 9 }), constW(1), 1.2, 0.5, 1)
	c.stroke(along(path, func(int, float64) float64 { return -9 }), constW(1), 1.2, 0.5, 1)
}

// 4 Brennende Augen: je Stufe ein Teufelsauge mit Schlitzpupille und kleiner Flamme, wächst mit der Stufe
func felEyePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	sc := growth(k) * 0.95
	var lid []pt
	for i := 0; i <= 12; i++ { // Mandelform
		t := float64(i)/12*2 - 1
		lid = append(lid, pt{t * 12, 6 * (1 - t*t)})
	}
	for i := 11; i >= 1; i-- {
		t := float64(i)/12*2 - 1
		lid = append(lid, pt{t * 12, -6 * (1 - t*t)})
	}
	lid = append(lid, lid[0])
	c.stroke(polyAt(s, lid, sc, false), constW(1.6), 1.8, 1, 0.8)
	c.stroke(polyAt(s, []pt{{0, -5}, {0, 5}}, sc, false), taper(2.2), 2.4, 1, 1)
	c.stroke(polyAt(s, []pt{{-4, 8}, {-2, 12}, {-4, 15}}, sc, false), taper2(2), 2, 0.7, 0.8)
	c.stroke(polyAt(s, []pt{{4, 8}, {3, 13}, {5, 17}}, sc, false), taper2(2), 2, 0.7, 0.8)
}

func felEyeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 8; i < len(path); i += 18 {
		s := path[i]
		c.stroke(ray(s.out(10, 0), s.n, 5+r.Float64()*5), taper2(2), 2, 0.8, 1)
	}
	c.stroke(along(path, felZero), constW(11), 11, 0.1, 0)
}

// 5 Risse: gezackte Spalten, aus denen Teufelsglut quillt: Haarriss entlang der Strecke plus verzweigte Querrisse
func felCrackPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pts := coarse(along(seg, jagged(r, 3, 3)), 3)
	c.stroke(pts, constW(1.1), 1.3, 0.7, 1)
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		l := (14 + 8*r.Float64()) * growth(k)
		p, a := s.out(-5, 0), s.n
		cr := []pt{p}
		for i := 0; i < 4; i++ {
			a += (r.Float64() - 0.5) * 1.1
			p = pt{p.x + math.Cos(a)*l/4, p.y + math.Sin(a)*l/4}
			cr = append(cr, p)
		}
		c.stroke(cr, constW(4.5), 4.5, 0.2, 0)
		c.stroke(cr, taper2(1.6), 1.8, 1, 1)
		c.stroke(ray(cr[2], a+0.8*sgn(j), l*0.4), taper2(1.2), 1.4, 0.8, 1)
	}
}

func felCrackMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	pts := coarse(along(path, jagged(r, 2.5, 4)), 4)
	c.stroke(pts, constW(6), 6, 0.15, 0)
	c.stroke(pts, constW(1.4), 1.6, 0.9, 1)
}
