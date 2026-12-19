package main

import (
	"math"
	"math/rand"
)

// Frost: fünf Motive (Eissplitter, Schneeflocken, Eiszapfen, Frostrisse, Frostwind); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.2, 0.5, 0.9}, rgb{0.55, 0.88, 1}, rgb{0.95, 1, 1}}
	deep := auraPalette{rgb{0.1, 0.3, 0.85}, rgb{0.4, 0.75, 1}, rgb{0.92, 1, 1}}
	white := auraPalette{rgb{0.35, 0.65, 0.95}, rgb{0.75, 0.95, 1}, rgb{1, 1, 1}}
	auraStyleSets["Frost"] = func() []auraStyle {
		return []auraStyle{
			{"Frost", "Eissplitter", pal, motifFrostPiece, motifFrostMax},
			{"Frost", "Schneeflocken", white, frostFlakePiece, frostFlakeMax},
			{"Frost", "Eiszapfen", deep, frostIciclePiece, frostIcicleMax},
			{"Frost", "Frostrisse", pal, frostShardPiece, frostShardMax},
			{"Frost", "Frostwind", white, frostWindPiece, frostWindMax},
		}
	}
}

// 2 Schneeflocken: sechs Arme mit V-Zweigen um ein Sechseck; ab Stufe 3 längere Arme
var (
	flakeArm    = []pt{{-1.4, 0}, {1.4, 0}, {1.4, 15}, {0, 17}, {-1.4, 15}}
	flakeBranch = []pt{{-4.5, 12}, {0, 7}, {4.5, 12}}
)

func snowflake(c *auraCanvas, s auraSpot, d, sc float64, branches bool) {
	center := auraSpot{p: s.out(d*sc, 0), n: s.n}
	for i := 0; i < 6; i++ {
		a := float64(i) * math.Pi / 3
		c.emb(center, flakeArm, 0, a, sc, false, 0.65)
		if branches {
			c.embLine(center, flakeBranch, 0, a, sc, 1.3, 0.75)
		}
	}
	c.emb(center, starPts(6, 4, 4), 0, 0, sc, false, 0.8)
}

func frostFlakePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	snowflake(c, midSpot(seg), 14, u*(1+0.05*float64(k)), k >= 2)
	if k >= 4 {
		snowflake(c, spotAt(seg, 0.08), 4, u*0.35, false)
	}
}

func frostFlakeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { snowflake(c, s, 18, 1.1, true) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { snowflake(c, s, 40, 0.45, false) })
}

// 3 Eiszapfen: Eiskante mit hängenden Zapfen verschiedener Länge (zeigen nach innen)
func icicle(c *auraCanvas, s auraSpot, l, sc float64) {
	c.emb(s, []pt{{-5, 0}, {5, 0}, {0.8, -l}, {-0.8, -l}}, 3, 0, sc, false, 0.65)
	c.embLine(s, []pt{{-1, -1}, {-0.3, -l * 0.6}}, 3, 0, sc, 0.7, 0.6) // Glanzkante
}

func frostIciclePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.poly(band(seg, 1*u, func(float64) float64 { return 5 * u }), 0.45) // Eiskante
	lengths := []float64{16, 26, 18, 30, 13}
	n := 2 + k/2
	for i := 0; i < n; i++ {
		icicle(c, spotAt(seg, (float64(i)+0.5)/float64(n)), lengths[(i+k)%len(lengths)], u)
	}
}

func frostIcicleMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 5, 10, func(s auraSpot, i int) {
		c.emb(s, []pt{{-3, 0}, {3, 0}, {0, 14 + 8*float64(i%2)}}, 6, 0, 1, false, 0.6) // Eiskrone nach außen
	})
}

// 4 Frostrisse: zersprungene Eisscholle, kantige Splitter mit dunklen Fugen
var shardShapes = [][]pt{
	{{-8, 0}, {2, -2}, {6, 9}, {-5, 12}},
	{{-4, 0}, {7, 2}, {4, 16}, {-6, 10}},
	{{-6, 2}, {5, 0}, {8, 8}, {0, 14}, {-7, 9}},
}

func frostShardPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		c.emb(s, shardShapes[(i+k)%len(shardShapes)], 1+3*float64(i%2), sgn(i)*0.3, u*1.6, false, 0.6)
	}
}

func frostShardMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, i int) {
		c.emb(s, shardShapes[i%len(shardShapes)], 12, sgn(i)*0.5, 1.3, false, 0.55)
	})
}

// 5 Frostwind: Böe als dicke, eingerollte Welle (Haken) mit Flocken davor
func gust(sc float64, dir float64) []pt {
	var outer, inner []pt
	for i := 0; i <= 16; i++ {
		t := float64(i) / 16
		a := t * 1.6 * math.Pi
		rad := (12 - 7*t) * sc
		w := (7 - 5*t) * sc
		x, y := dir*(-14*sc*(1-t)+math.Sin(a)*rad), 6*sc+rad-math.Cos(a)*rad
		nx, ny := dir*math.Sin(a), -math.Cos(a)
		outer = append(outer, pt{x + nx*w/2, y + ny*w/2})
		inner = append(inner, pt{x - nx*w/2, y - ny*w/2})
	}
	for i := len(inner) - 1; i >= 0; i-- {
		outer = append(outer, inner[i])
	}
	return outer
}

func frostWindPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	c.emb(s, gust(0.75, sgn(k)), 0, 0, u, false, 0.6)
	if k >= 3 {
		c.emb(s, starPts(6, 3, 1.4), 24, 0, u, false, 0.9)
	}
}

func frostWindMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { c.emb(s, gust(0.75, sgn(i)), 2, 0, 1.4, false, 0.6) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.emb(s, starPts(6, 4, 1.8), 22, 0, 1, false, 0.9) })
}
