package main

import (
	"math"
	"math/rand"
)

// Arkan: fünf Motive (Runenband, Arkane Kugeln, Arkane Geschosse, Sternfunken, Siegelkreis); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.5, 0.2, 0.9}, rgb{0.8, 0.5, 1}, rgb{1, 0.92, 1}}
	pink := auraPalette{rgb{0.75, 0.15, 0.8}, rgb{1, 0.5, 0.95}, rgb{1, 0.95, 1}}
	blue := auraPalette{rgb{0.3, 0.25, 0.95}, rgb{0.6, 0.6, 1}, rgb{0.97, 0.97, 1}}
	auraStyleSets["Arcane"] = func() []auraStyle {
		return []auraStyle{
			{"Arcane", "Runenband", pal, motifArcanePiece, motifArcaneMax},
			{"Arcane", "Arkane Kugeln", blue, arcaneOrbPiece, arcaneOrbMax},
			{"Arcane", "Arkane Geschosse", pink, arcaneMissilePiece, arcaneMissileMax},
			{"Arcane", "Sternfunken", pal, arcaneStarPiece, arcaneStarMax},
			{"Arcane", "Siegelkreis", blue, arcaneSealPiece, arcaneSealMax},
		}
	}
}

// 2 Arkane Kugeln: Kugel auf schräger Umlaufbahn, mit jeder Stufe ein Trabant mehr
func orbit(c *auraCanvas, s auraSpot, d, sc float64, moons int) {
	p := s.out(d*sc, 0)
	tilt := s.n + 0.5
	c.ellRing(p, tilt, 18*sc, 9*sc, 1.1*sc+0.4, 0.5)
	c.disc(p, 5*sc, 0.85)
	for i := 0; i < moons; i++ {
		a := 0.6 + float64(i)*2.1
		x, y := math.Cos(a)*18*sc, math.Sin(a)*9*sc
		c.disc(pt{p.x + x*math.Cos(tilt) - y*math.Sin(tilt), p.y + x*math.Sin(tilt) + y*math.Cos(tilt)}, 2.6*sc, 0.95)
	}
}

func arcaneOrbPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	orbit(c, midSpot(seg), 12, u, (k+1)/2)
}

func arcaneOrbMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { orbit(c, s, 5, 1.3, 3) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.disc(s.out(18, 0), 4, 0.8) })
}

// 3 Arkane Geschosse: spitze Geschosse, schräg nach außen, mit einer Spur aus kleiner werdenden Kugeln
var missileBody = []pt{{0, 14}, {4.5, 0}, {0, -5}, {-4.5, 0}}

func missile(c *auraCanvas, s auraSpot, d, lean, sc float64) {
	c.emb(s, missileBody, d, lean, sc, false, 0.9)
	for i := 1; i <= 3; i++ {
		rad := 3.6 - 0.7*float64(i)
		c.emb(s, shift(ellPts(rad, rad, 14), 0, -2-float64(i)*7), d, lean, sc, false, 0.75)
	}
}

func arcaneMissilePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		missile(c, spotAt(seg, (float64(i)+0.5)/float64(n)), 14, -0.7*sgn(i+k), u*(0.9+0.1*float64(i%2)))
	}
}

func arcaneMissileMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { missile(c, s, 14, 0, 1.3) }) // Geschoss bricht gerade nach außen aus
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.disc(s.out(12, 0), 3, 0.8) })
}

// 4 Sternfunken: achtzackiger Stern mit dunkler Mitte (Ring), der mit der Stufe wächst
func arcaneStar(c *auraCanvas, s auraSpot, d, sc float64) {
	center := auraSpot{p: s.out(d*sc, 0), n: s.n}
	c.emb(center, starPts(8, 14, 6), 0, 0, sc, false, 0.6)
	c.emb(center, starPts(4, 9, 3), 0, math.Pi/4, sc, false, 0.25)
	c.cut(ringPts(center.p, 4*sc, 16), 0.15)
	c.annulus(center.p, 1.5*sc, 2.6*sc, 0.4)
}

func arcaneStarPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	arcaneStar(c, midSpot(seg), 12, u*(1+0.04*float64(k)))
	if k >= 3 {
		c.emb(spotAt(seg, 0.1), starPts(4, 5, 1.4), 6, 0, u, false, 0.9)
	}
}

func arcaneStarMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { arcaneStar(c, s, 16, 1.3) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.emb(s, starPts(4, 8, 2), 20, 0, 1, false, 0.9) })
}

// 5 Siegelkreis: Kreis mit eingeschriebenem Dreieck und Mittelpunkt; ab Stufe 4 ein zweites, gedrehtes Dreieck
func sigil(c *auraCanvas, s auraSpot, d, sc float64, hexagram bool) {
	p := s.out(d*sc, 0)
	center := auraSpot{p: p, n: s.n}
	rad := 13 * sc
	c.annulus(p, rad-1.4*sc-0.3, rad+0.3, 0.75)
	tri := func(a float64) []pt {
		var pts []pt
		for i := 0; i <= 3; i++ {
			b := a + float64(i)*2*math.Pi/3
			pts = append(pts, pt{math.Cos(b) * 11, math.Sin(b) * 11})
		}
		return pts
	}
	c.embLine(center, tri(math.Pi/2), 0, 0, sc, 1.2, 0.85)
	if hexagram {
		c.embLine(center, tri(-math.Pi/2), 0, 0, sc, 1.2, 0.85)
	}
	c.disc(p, 2.4*sc, 1)
}

func arcaneSealPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	sigil(c, midSpot(seg), 13, u, k >= 4)
}

func arcaneSealMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { sigil(c, s, 5, 1.4, true) })
	repeat(path, 20, 60, func(s auraSpot, i int) { c.line(s, glyphs[i%len(glyphs)], 0, 1.2, false, 1.6, 1) })
}
