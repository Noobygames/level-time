package main

import (
	"math"
	"math/rand"
)

// Mond (Lunar): fünf Motive (Mondphasen, Sternschnuppen, Sternbild, Silberhalo, Sternblüte); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.35, 0.5, 0.95}, rgb{0.8, 0.85, 1}, rgb{1, 0.97, 0.8}}
	silver := auraPalette{rgb{0.45, 0.55, 0.8}, rgb{0.85, 0.9, 1}, rgb{1, 1, 1}}
	indigo := auraPalette{rgb{0.25, 0.3, 0.85}, rgb{0.6, 0.7, 1}, rgb{0.95, 0.95, 1}}
	auraStyleSets["Lunar"] = func() []auraStyle {
		return []auraStyle{
			{"Lunar", "Mondphasen", pal, motifMoonPiece, motifMoonMax},
			{"Lunar", "Sternschnuppen", silver, lunarFallPiece, lunarFallMax},
			{"Lunar", "Sternbild", indigo, lunarConstPiece, lunarConstMax},
			{"Lunar", "Silberhalo", silver, lunarHaloPiece, lunarHaloMax},
			{"Lunar", "Sternblüte", pal, lunarBloomPiece, lunarBloomMax},
		}
	}
}

func lunarZero(int, float64) float64 { return 0 }

// lunarStar: vierzackiger Stern aus Linien (Funkeln)
func lunarStar(c *auraCanvas, p pt, rad, inten float64) {
	c.stroke([]pt{{p.x - rad, p.y}, {p.x + rad, p.y}}, taper(1.5), 1.6, inten, 1)
	c.stroke([]pt{{p.x, p.y - rad}, {p.x, p.y + rad}}, taper(1.5), 1.6, inten, 1)
	c.dot(p, rad*0.3, inten)
}

var (
	star5     = starPts(5, 11, 4.5)
	starPetal = lobe(16, 4.5, 4.5, 0, leafProf)
	star4     = starPts(4, 10, 2.6)
	cometTail = []pt{{0, 5}, {-34, 1}, {-36, 0}, {-34, -1}, {0, -5}}
)

// shootingStar: fünfzackiger Stern mit spitzem Schweif entlang der Strecke (Schweif zeigt zurück)
func shootingStar(c *auraCanvas, s auraSpot, d, sc, dir float64) {
	tail := cometTail
	if dir < 0 {
		tail = rot(cometTail, math.Pi)
	}
	c.emb(s, rot(tail, -0.25*dir), d, 0, sc, false, 0.5)
	c.emb(s, star5, d, 0, sc, false, 0.8)
}

// 2 Sternschnuppen: Sterne mit Schweif, die mit der Stufe zahlreicher und länger werden
func lunarFallPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.6)/(float64(n)+0.2))
		shootingStar(c, s, 8+5*float64(i%2), u, 1)
	}
	if k >= 4 {
		c.emb(spotAt(seg, 0.1), starPts(4, 5, 1.5), 2, 0, u, false, 0.9)
	}
}

func lunarFallMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 60, func(s auraSpot, i int) { shootingStar(c, s, 20, 1.1, sgn(i)) })
	repeat(path, 50, 60, func(s auraSpot, _ int) { c.emb(s, star4, 20, 0, 0.8, false, 0.8) })
}

// 3 Sternbild: gefüllte Vierzack-Sterne verschiedener Größe, mit dünnen Linien verbunden
func lunarConstPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	fs := []float64{0.15, 0.5, 0.85}
	ds := []float64{4, 14, 6}
	var pts []pt
	for i, f := range fs {
		pts = append(pts, spotAt(seg, f).out(ds[i]*u, 0))
	}
	c.stroke(pts, constW(0.9), 1.1, 0.5, 1)
	for i, f := range fs {
		sc := u * (0.55 + 0.25*float64((i+k)%3))
		if i == 1 {
			sc = u * (0.6 + 0.08*float64(k))
		}
		c.emb(spotAt(seg, f), star4, ds[i]/sc*u, 0, sc, false, 1)
	}
}

func lunarConstMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	s := path[len(path)/2] // Leitstern: achtzackig
	c.emb(s, starPts(8, 18, 4), 20, 0, 1, false, 0.8)
	c.emb(s, star4, 20, math.Pi/4, 1.5, false, 0.4)
	repeat(path, 32, 50, func(s auraSpot, _ int) { c.emb(s, star4, 22, 0, 0.7, false, 0.7) })
}

// 4 Silberhalo: Sicheln, die sich nach außen öffnen, mit Halo-Ring dahinter
func lunarHaloPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	p := s.out(12*u, 0)
	rad := 12 * u
	if k >= 3 {
		c.stroke(ringPts(p, rad+5*u, 40), constW(1), 1.3, 0.45, 0.5)
	}
	c.moonDir(p, rad, rad*1.25, s.n, 0.9)
	for _, f := range []float64{0.12, 0.88} {
		c.disc(spotAt(seg, f).out(4*u, 0), 1.6*u, 0.8)
	}
}

func lunarHaloMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) {
		p := s.out(20, 0)
		c.stroke(ringPts(p, 16, 40), constW(1.2), 1.5, 0.5, 0.5)
		c.moonDir(p, 13, 16, s.n+math.Pi, 0.8) // Gegensichel, öffnet nach innen
	})
}

// 5 Sternblüte: Sternblume aus sechs Blättern (ab Stufe 3 mit Zwischenblättern) und heller Mitte

func starBloom(c *auraCanvas, s auraSpot, d, sc float64, full bool) {
	center := auraSpot{p: s.out(d*sc, 0), n: s.n}
	for i := 0; i < 6; i++ {
		c.emb(center, starPetal, 3, float64(i)*math.Pi/3, sc, false, 0.7)
		if full {
			c.emb(center, starPetal, 2, float64(i)*math.Pi/3+math.Pi/6, sc*0.55, false, 0.5)
		}
	}
	c.annulus(center.p, 2.2*sc, 4*sc, 1)
}

func lunarBloomPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	starBloom(c, midSpot(seg), 14, u*0.8, k >= 3)
}

func lunarBloomMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { starBloom(c, s, 20, 1, true) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { lunarStar(c, s.out(22, 0), 7, 0.9) })
}
