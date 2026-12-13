package main

import (
	"math"
	"math/rand"
)

// Blut: fünf Stile (Blutstropfen, Klingenhiebe, Pulsadern, Dornenranke, Tropfenring)
func init() {
	pal := auraPalette{rgb{0.55, 0.03, 0.05}, rgb{0.9, 0.15, 0.15}, rgb{1, 0.85, 0.85}}
	dark := auraPalette{rgb{0.4, 0.02, 0.04}, rgb{0.75, 0.08, 0.1}, rgb{1, 0.7, 0.65}}
	bright := auraPalette{rgb{0.7, 0.05, 0.1}, rgb{1, 0.25, 0.2}, rgb{1, 0.9, 0.85}}
	auraStyleSets["Blood"] = func() []auraStyle {
		return []auraStyle{
			{"Blood", "Blutstropfen", pal, bloodDropPiece, bloodDropMax},
			{"Blood", "Klingenhiebe", bright, bloodSlashPiece, bloodSlashMax},
			{"Blood", "Pulsadern", dark, bloodVeinPiece, bloodVeinMax},
			{"Blood", "Dornenranke", dark, bloodThornPiece, bloodThornMax},
			{"Blood", "Tropfenring", pal, bloodBeadPiece, bloodBeadMax},
		}
	}
}

func bloodZero(int, float64) float64 { return 0 }

// 1 Blutstropfen: aufrecht fallende Tropfen mit Schlieren darüber, drei je Stufe, größer mit der Stufe
func bloodDropPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 3; j++ {
		s := seg[(len(seg)-1)*(2*j+1)/6]
		sc := 1.5 * growth(k) * (0.8 + 0.4*r.Float64())
		y := s.p.y + 5 + r.Float64()*6
		x := s.p.x
		c.stroke([]pt{{x, y - 14*sc}, {x, y}}, taper2(1.2), 1.4, 0.5, 0.5) // Schliere
		c.stroke([]pt{{x, y - 2}, {x, y + 8*sc - 2}}, func(t float64) float64 { return 0.8 + 4*t*sc }, 5*sc+1, 0.4, 0)
		c.dot(pt{x, y + 6*sc}, 4.2*sc, 1)
		c.dot(pt{x - 1.4*sc, y + 4.6*sc}, 1.3*sc, 0.9) // Glanzpunkt
	}
}

func bloodDropMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, bloodZero), constW(9), 9, 0.14, 0)
	c.stroke(along(path, bloodZero), constW(1.3), 1.5, 0.8, 1)
}

// 2 Klingenhiebe: drei parallele Kratzer quer über die Strecke, je Stufe ein Hieb
func bloodSlashPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	s := midSpot(seg)
	dir := s.tangent() + 0.9*sgn(k)
	for j := -1; j <= 1; j++ {
		p := s.out(0, float64(j)*6)
		l := (22 + 5*float64(1-j*j)) * growth(k)
		a := pt{p.x - math.Cos(dir)*l/2, p.y - math.Sin(dir)*l/2}
		b := pt{p.x + math.Cos(dir)*l/2, p.y + math.Sin(dir)*l/2}
		c.stroke([]pt{a, b}, taper(5), 5, 0.3, 0)
		c.stroke([]pt{a, b}, taper(2.2), 2.4, 1, 1)
	}
}

func bloodSlashMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for _, off := range []float64{-4, 4} { // Rake-Spur entlang der Form
		c.stroke(along(path, func(int, float64) float64 { return off }), taper(1.8), 2, 0.7, 1)
	}
}

// 3 Pulsadern: eine durchgehende geschlängelte Ader mit pulsierender Dicke und kleinen Abzweigen
func bloodVeinPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pts := along(seg, func(i int, t float64) float64 { return 3 * math.Sin(float64(i)*0.22) })
	c.stroke(pts, func(t float64) float64 { return 7 + 3.5*math.Sin(t*math.Pi*5) }, 11, 0.3, 0)
	c.stroke(pts, func(t float64) float64 { return 3 + 1.5*math.Sin(t*math.Pi*5) }, 4.5, 0.9, 0.6)
	{
		s, j := seg[len(seg)/2], k
		br := []pt{s.out(3, 0), s.out(10, 4*sgn(j)), s.out(17, -2*sgn(j)), s.out(22, 5*sgn(j))}
		c.stroke(br, taper2(1.6), 1.8, 0.8, 1)
	}
}

func bloodVeinMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, bloodZero), constW(15), 15, 0.1, 0)
	c.stroke(along(path, func(i int, t float64) float64 { return 3 * math.Sin(float64(i)*0.22) }), constW(1), 1.2, 0.5, 1)
}

// 4 Dornenranke: Ranke mit abwechselnd zur Seite zeigenden Dornen, die mit der Stufe länger werden
func bloodThornPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	pts := along(seg, func(i int, t float64) float64 { return 6 * math.Sin(float64(i)*0.16) })
	c.stroke(pts, constW(1.8), 2, 0.9, 1)
	for i, j := 4, 0; i < len(seg)-2; i, j = i+9, j+1 {
		s := seg[i]
		base := s.out(6*math.Sin(float64(i)*0.16), 0)
		l := (11 + 5*r.Float64()) * growth(k)
		c.stroke(ray(base, s.n+0.7*sgn(j), l), taper2(2.4), 2.4, 1, 1)
	}
}

func bloodThornMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for i := 10; i < len(path); i += 17 {
		s := path[i]
		c.stroke(ray(s.out(5, 0), s.n+0.5*sgn(i/17), 11+r.Float64()*5), taper2(2.8), 2.8, 0.9, 1)
	}
}

// 5 Tropfenring: einzelne Blutperlen in Reihe (Punktglyphen), Größe wächst mit der Stufe, die mittlere ist die größte
func bloodBeadPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	for j := 0; j < 5; j++ {
		s := seg[(len(seg)-1)*j/4]
		rad := (3 + 0.6*float64(k)) * (1 - 0.18*math.Abs(float64(j)-2))
		c.dot(s.p, rad*2, 0.18)
		c.dot(s.p, rad, 1)
		c.dot(pt{s.p.x - rad*0.3, s.p.y - rad*0.3}, rad*0.35, 0.9)
	}
}

func bloodBeadMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, bloodZero), constW(1.1), 1.3, 0.6, 1)
	c.stroke(along(path, bloodZero), constW(10), 10, 0.1, 0)
}
