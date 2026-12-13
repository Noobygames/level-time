package main

import (
	"math"
	"math/rand"
)

// Feuer: fünf Stile (Flammenzungen, Glutfunken, Feuerring, Phönixfeder, Meteorfunken)
func init() {
	pal := auraPalette{rgb{0.9, 0.1, 0}, rgb{1, 0.33, 0.02}, rgb{1, 0.9, 0.4}}
	amber := auraPalette{rgb{0.85, 0.2, 0}, rgb{1, 0.55, 0.05}, rgb{1, 0.95, 0.55}}
	crimson := auraPalette{rgb{0.75, 0.02, 0.05}, rgb{1, 0.2, 0.05}, rgb{1, 0.8, 0.5}}
	auraStyleSets["Fire"] = func() []auraStyle {
		return []auraStyle{
			{"Fire", "Flammenzungen", pal, fireTonguePiece, fireTongueMax},
			{"Fire", "Glutfunken", amber, fireEmberPiece, fireEmberMax},
			{"Fire", "Feuerring", crimson, fireRingPiece, fireRingMax},
			{"Fire", "Phönixfeder", amber, fireFeatherPiece, fireFeatherMax},
			{"Fire", "Meteorfunken", pal, fireMeteorPiece, fireMeteorMax},
		}
	}
}

// fireTongue: aufrechte, geschwungene Flamme am Fußpunkt p (Höhe h, Breite w)
func fireTongue(c *auraCanvas, p pt, h, w, lean float64) {
	pts := []pt{p, {p.x + lean*0.3, p.y - h*0.3}, {p.x - lean*0.4, p.y - h*0.62}, {p.x + lean, p.y - h}}
	c.stroke(pts, taper2(w*1.8), w*1.8, 0.28, 0)
	c.stroke(pts, taper2(w), w, 0.9, 1)
}

// 1 Flammenzungen: je Stufe drei aufrechte Flammen mit kleiner Innenflamme, größer mit der Stufe
func fireTonguePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		h := (26 + 10*r.Float64()) * growth(k)
		lean := (r.Float64() - 0.5) * 12
		fireTongue(c, s.p, h, 6.5, lean)
		fireTongue(c, pt{s.p.x, s.p.y - 1}, h*0.55, 3, lean*0.5)
	}
}

func fireTongueMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 4; i < len(path); i += 20 {
		fireTongue(c, path[i].p, 12+r.Float64()*10, 3, (r.Float64()-0.5)*5)
	}
}

// 2 Glutfunken: viele kleine Punkte steigen auf, mit kurzer Spur nach unten
func fireEmberPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 5+k; j++ {
		s := seg[r.Intn(len(seg))]
		p := s.out(r.Float64()*14-4, (r.Float64()-0.5)*10)
		l := 6 + r.Float64()*10
		c.stroke([]pt{{p.x - 1, p.y + l}, p}, taper2(1.6), 1.6, 0.4, 0)
		c.dot(p, 1.6+r.Float64()*1.4, 0.95)
	}
}

func fireEmberMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return -2 }), constW(10), 10, 0.14, 0)
	for i := 0; i < len(path); i += 7 {
		c.dot(path[i].out(8+r.Float64()*14, 0), 1.2, 0.8)
	}
}

// 3 Feuerring: durchgehendes, wogendes Flammenband entlang der Form
func fireRingPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	ph := r.Float64() * 6
	wave := func(i int, t float64) float64 { return 3 + 4*math.Sin(ph+t*14)*math.Sin(math.Pi*t) }
	pts := along(seg, wave)
	c.stroke(pts, constW(14), 14, 0.26, 0)
	c.stroke(pts, taper(6), 6, 0.9, 1)
	c.stroke(along(seg, func(i int, t float64) float64 { return 1 }), taper(2.2), 2.2, 1, 1)
}

func fireRingMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 3; i < len(path); i += 9 { // Zacken nach außen
		s := path[i]
		c.stroke(ray(s.out(5, 0), s.n+(r.Float64()-0.5)*0.5, 8+r.Float64()*9), taper2(2.2), 2.2, 0.9, 1)
	}
}

// 4 Phönixfeder: radial nach außen, Schaft mit schrägen Fahnen, je Stufe eine große Feder
func fireFeatherPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	l := 28 * growth(k)
	c.stroke(ray(s.p, s.n, l), taper2(3.4), 3.4, 0.9, 1)
	for j := 1; j <= 6; j++ {
		base := s.out(float64(j)*l/7, 0)
		bl := (l * 0.42) * (1 - float64(j)/9)
		for _, side := range []float64{-1, 1} {
			c.stroke(ray(base, s.n+side*0.95, bl), taper2(1.8), 1.8, 0.7, 0.8)
		}
	}
	c.dot(s.out(l, 0), 2.6, 0.9)
}

func fireFeatherMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return -4 }), constW(8), 8, 0.2, 0)
	c.stroke(along(path, func(int, float64) float64 { return -4 }), constW(1.4), 1.4, 0.9, 1)
}

// 5 Meteorfunken: schräg fallende Funken mit hellem Kopf und langem Schweif (tangential/diagonal)
func fireMeteorPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	const fall = math.Pi * 0.38 // Fallrichtung schräg nach unten rechts
	for j := 0; j < 2; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/4]
		l := (26 + 12*r.Float64()) * growth(k)
		head := s.out(4+r.Float64()*6, 0)
		tail := pt{head.x - math.Cos(fall)*l, head.y - math.Sin(fall)*l}
		c.stroke([]pt{tail, head}, taper2(5), 5, 0.3, 0)
		c.stroke([]pt{tail, head}, func(t float64) float64 { return 0.6 + 2.4*t }, 3, 0.9, 1)
		c.dot(head, 3, 1)
	}
}

func fireMeteorMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 10; i < len(path); i += 20 {
		s := path[i]
		a := s.out(14, 0)
		c.stroke([]pt{a, {a.x - 10, a.y - 7}}, taper2(1.4), 1.4, 0.8, 1)
		c.dot(a, 2.2, 1)
	}
}
