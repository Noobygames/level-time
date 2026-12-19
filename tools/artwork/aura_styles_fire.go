package main

import (
	"math"
	"math/rand"
)

// Feuer: fünf Motive (Flammenzungen, Glutfunken, Feuerring, Phönixfeder, Meteorfunken); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.9, 0.1, 0}, rgb{1, 0.33, 0.02}, rgb{1, 0.9, 0.4}}
	amber := auraPalette{rgb{0.85, 0.2, 0}, rgb{1, 0.55, 0.05}, rgb{1, 0.95, 0.55}}
	crimson := auraPalette{rgb{0.75, 0.02, 0.05}, rgb{1, 0.2, 0.05}, rgb{1, 0.8, 0.5}}
	auraStyleSets["Fire"] = func() []auraStyle {
		return []auraStyle{
			{"Fire", "Flammenzungen", pal, motifFirePiece, motifFireMax},
			{"Fire", "Glutfunken", amber, fireEmberPiece, fireEmberMax},
			{"Fire", "Feuerring", crimson, fireRingPiece, fireRingMax},
			{"Fire", "Phönixfeder", amber, fireFeatherPiece, fireFeatherMax},
			{"Fire", "Meteorfunken", pal, fireMeteorPiece, fireMeteorMax},
		}
	}
}

// 2 Glutfunken: kantige Glutstücke mit Funkentropfen, die nach außen steigen
var emberBody = []pt{{-7, 0}, {-3, -4}, {5, -3}, {8, 2}, {3, 6}, {-5, 5}}

func ember(c *auraCanvas, s auraSpot, a, sc float64, sparks int) {
	c.emb(s, emberBody, 2, a, sc, false, 0.6)
	c.emb(s, rot(emberBody, 0.4), 2, a, sc*0.45, false, 0.6) // heißer Kern
	for i := 0; i < sparks; i++ {
		x := float64(i)*7 - float64(sparks-1)*3.5
		c.emb(auraSpot{p: s.out(0, x*sc), n: s.n}, dropPts(2.2, 6.5), 11+5*float64((i+1)%2), 0, sc, false, 0.85)
	}
}

func fireEmberPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		ember(c, spotAt(seg, (float64(i)+0.5)/float64(n)), sgn(i)*0.5, u*1.5, (k+1)/2)
	}
}

func fireEmberMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, i int) { c.emb(s, dropPts(3, 8), 22+6*float64(i%2), 0, 1, false, 0.9) })
	s := path[len(path)/2]
	ember(c, s, 0, 1.6, 0)
}

// 3 Feuerring: geschlossene Flammenwand, deren Spitzen sich im Wind neigen
func flameWall(n int, low, high, lean float64) func(t float64) float64 {
	return func(t float64) float64 {
		f := math.Mod(t*float64(n)+lean, 1)
		return low + (high-low)*math.Pow(f, 2.2) // langsam steigend, dann scharfe Spitze
	}
}

func fireRingPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.poly(band(seg, -2*u, flameWall(3, 3*u, (18+2*float64(k))*u, 0.1)), 0.5)
	c.poly(band(seg, -1*u, flameWall(3, 1*u, 9*u, 0.25)), 0.5) // helle innere Zungen
}

func fireRingMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 7, 14, func(s auraSpot, i int) {
		c.emb(s, lobe(28+6*float64(i%2), 4, 3, 6, flameProf), 4, 0, 1, false, 0.55)
	})
}

// 4 Phönixfeder: Federfächer, Federn mit Kiel und gezacktem Ende
var featherBody = lobe(32, 4.5, 4.5, 3, func(t float64) float64 { return math.Pow(math.Sin(math.Pi*math.Min(1, t*1.05)), 0.6) })

func feather(c *auraCanvas, s auraSpot, d, a, sc float64) {
	c.emb(s, featherBody, d, a, sc, false, 0.55)
	c.embLine(s, []pt{{0, 0}, {1.5, 24}}, d, a, sc, 0.8, 0.6)
}

func featherFan(c *auraCanvas, s auraSpot, n int, sc float64) {
	for i := 0; i < n; i++ {
		a := (float64(i) - float64(n-1)/2) * 0.42
		feather(c, s, -4, a, sc*(1-0.12*math.Abs(a)))
	}
}

func fireFeatherPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	featherFan(c, midSpot(seg), 1+(k+1)/2, u)
}

func fireFeatherMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) { featherFan(c, s, 5, 1.05) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.emb(s, dropPts(3, 8), 20, 0, 1, false, 0.9) })
}

// 5 Meteorfunken: glühender Brocken, der schräg nach innen fällt, mit Flammenschweif nach außen
var meteorTail = lobe(30, 6, 6, 0, func(t float64) float64 { return math.Pow(1-t, 0.7) })

func meteor(c *auraCanvas, s auraSpot, d, a, sc float64) {
	c.emb(s, meteorTail, d, a, sc, false, 0.5)
	c.emb(s, rot(starPts(7, 7, 5), 0.2), d, a, sc, false, 0.9)
}

func fireMeteorPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		meteor(c, spotAt(seg, (float64(i)+0.5)/float64(n)), 4+6*float64(i%2), -0.6, u*(0.8+0.1*float64(i%2)))
	}
}

func fireMeteorMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) { meteor(c, s, 6, 0.6, 1.1) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.disc(s.out(22, 0), 2.5, 1) })
}
