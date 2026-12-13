package main

import (
	"math"
	"math/rand"
)

// Arkan: fünf Stile (Runenband, Arkane Kugeln, Arkane Geschosse, Sternfunken, Siegelkreis)
func init() {
	pal := auraPalette{rgb{0.5, 0.2, 0.9}, rgb{0.8, 0.5, 1}, rgb{1, 0.92, 1}}
	pink := auraPalette{rgb{0.75, 0.15, 0.8}, rgb{1, 0.5, 0.95}, rgb{1, 0.95, 1}}
	blue := auraPalette{rgb{0.3, 0.25, 0.95}, rgb{0.6, 0.6, 1}, rgb{0.97, 0.97, 1}}
	auraStyleSets["Arcane"] = func() []auraStyle {
		return []auraStyle{
			{"Arcane", "Runenband", pal, arcaneRunePiece, arcaneRuneMax},
			{"Arcane", "Arkane Kugeln", blue, arcaneOrbPiece, arcaneOrbMax},
			{"Arcane", "Arkane Geschosse", pink, arcaneMissilePiece, arcaneMissileMax},
			{"Arcane", "Sternfunken", pal, arcaneStarPiece, arcaneStarMax},
			{"Arcane", "Siegelkreis", blue, arcaneSealPiece, arcaneSealMax},
		}
	}
}

// arcaneCircle: Kreispolygon um m
func arcaneCircle(m pt, rad float64) []pt {
	pts := make([]pt, 25)
	for i := range pts {
		a := float64(i) * 2 * math.Pi / 24
		pts[i] = pt{m.x + math.Cos(a)*rad, m.y + math.Sin(a)*rad}
	}
	return pts
}

// Runenzeichen (lokal, aufrecht): fünf Glyphen aus wenigen Strichen
var arcaneGlyphs = [][][]pt{
	{{{0, 8}, {0, -8}}, {{-5, 3}, {0, 8}, {5, 3}}, {{-5, -3}, {5, -3}}},
	{{{-5, 8}, {-5, -8}, {5, 8}, {5, -8}}},
	{{{0, 8}, {-6, -6}, {6, -6}, {0, 8}}, {{0, 3}, {0, -2}}},
	{{{-5, 8}, {5, 0}, {-5, -8}}, {{5, 8}, {5, -8}}},
	{{{-6, 0}, {0, 8}, {6, 0}, {0, -8}, {-6, 0}}, {{0, 3}, {0, -3}}},
}

// 1 Runenband: je Stufe zwei aufrechte Runen in einer Raute, Zeichen wechseln
func arcaneRunePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	c.stroke(polyAt(s, []pt{{0, 11}, {8, 0}, {0, -11}, {-8, 0}, {0, 11}}, 1.7, true), constW(1.3), 1.4, 0.6, 0.5)
	for _, g := range arcaneGlyphs[(k-1)%len(arcaneGlyphs)] {
		c.stroke(polyAt(s, g, 1.2, true), constW(1.8), 2, 1, 1)
	}
}

func arcaneRuneMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(16), 16, 0.1, 0)
	for i := 0; i < len(path); i += 6 {
		c.dot(path[i].p, 1, 0.6)
	}
}

// 2 Arkane Kugeln: Kugel mit kleinem Satelliten auf einem Ring, wächst mit der Stufe
func arcaneOrbPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	rad := 4 + 1.5*float64(k)
	c.dot(s.p, rad*2, 0.2)
	c.dot(s.p, rad, 1)
	c.stroke(arcaneCircle(s.p, rad*2.1), constW(1), 1, 0.55, 0.5)
	a := r.Float64() * 6
	c.dot(pt{s.p.x + math.Cos(a)*rad*2.1, s.p.y + math.Sin(a)*rad*2.1}, 1.8, 1)
}

func arcaneOrbMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 10; i < len(path); i += 20 {
		c.dot(path[i].out(15, 0), 1.8, 0.9)
	}
	c.stroke(along(path, func(int, float64) float64 { return 0 }), constW(10), 10, 0.1, 0)
}

// 3 Arkane Geschosse: parallele, leicht gekrümmte Streifen schießen schräg nach außen, mit Funken am Ende
func arcaneMissilePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		l := (20 + 8*r.Float64()) * growth(k)
		var pts []pt
		for i := 0; i <= 8; i++ {
			t := float64(i) / 8
			pts = append(pts, s.out(t*l*math.Cos(0.35), t*l*math.Sin(0.35)+4*math.Sin(math.Pi*t)))
		}
		c.stroke(pts, func(t float64) float64 { return 1 + 3.5*t }, 4.5, 0.45, 0.5)
		c.dot(pts[len(pts)-1], 3, 1)
		c.dot(pts[len(pts)-1], 6, 0.2)
	}
}

func arcaneMissileMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 4; i < len(path); i += 10 {
		c.dot(path[i].out(6+r.Float64()*14, 0), 1.2, 0.8)
	}
}

// arcaneStar: Vierzack-Stern mit dünnem Diagonalkreuz
func arcaneStar(c *auraCanvas, p pt, rad float64) {
	c.dot(p, rad*0.5, 0.9)
	c.dot(p, rad*1.2, 0.18)
	for i := 0; i < 4; i++ {
		a := float64(i) * math.Pi / 2
		l := rad
		if i%2 == 1 {
			l = rad * 0.7
		}
		c.stroke(ray(p, a, l), taper2(rad*0.28), rad*0.28, 0.9, 1)
	}
}

// 4 Sternfunken: viele Sternchen unterschiedlicher Größe, locker verstreut
func arcaneStarPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 4; j++ {
		s := seg[r.Intn(len(seg))]
		arcaneStar(c, s.out(r.Float64()*18-4, 0), (3.5+r.Float64()*6)*growth(k)*0.8)
	}
}

func arcaneStarMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 5; i < len(path); i += 12 {
		c.dot(path[i].out(r.Float64()*20-4, 0), 1, 0.9)
	}
	arcaneStar(c, path[len(path)-1].out(10, 0), 14)
}

// 5 Siegelkreis: je Stufe ein geometrisches Siegel (Kreis mit Dreieck oder Dreieck-Paar) nach außen versetzt
func arcaneSealPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	m := s.out(10, 0)
	rad := 13.0 * growth(k)
	c.stroke(arcaneCircle(m, rad), constW(1.2), 1.4, 0.9, 1)
	for t := 0; t < 1+k%2; t++ {
		var tri []pt
		for i := 0; i <= 3; i++ {
			a := -math.Pi/2 + float64(i)*2*math.Pi/3 + float64(t)*math.Pi/3
			tri = append(tri, pt{m.x + math.Cos(a)*rad, m.y + math.Sin(a)*rad})
		}
		c.stroke(tri, constW(1.1), 1.3, 0.8, 1)
	}
}

func arcaneSealMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	line := along(path, func(int, float64) float64 { return 6 })
	c.stroke(line, constW(1.2), 1.4, 0.7, 1)
	c.stroke(line, constW(10), 10, 0.1, 0)
}
