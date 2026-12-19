package main

import (
	"math"
	"math/rand"
)

// Schatten: fünf Motive (Rauchranken, Leere Augen, Schattentropfen, Tentakel, Dunkle Runen); Stil 1 in aura_motifs.go
func init() {
	smoke := auraPalette{rgb{0.3, 0.1, 0.5}, rgb{0.55, 0.3, 0.8}, rgb{0.85, 0.7, 1}}
	eye := auraPalette{rgb{0.4, 0.1, 0.6}, rgb{0.75, 0.35, 0.95}, rgb{1, 0.85, 1}}
	drip := auraPalette{rgb{0.25, 0.08, 0.45}, rgb{0.5, 0.25, 0.75}, rgb{0.9, 0.75, 1}}
	rune := auraPalette{rgb{0.45, 0.15, 0.7}, rgb{0.8, 0.45, 1}, rgb{1, 0.9, 1}}
	auraStyleSets["Shadow"] = func() []auraStyle {
		return []auraStyle{
			{"Shadow", "Rauchranken", smoke, motifShadowPiece, motifShadowMax},
			{"Shadow", "Leere Augen", eye, shadowEyePiece, shadowEyeMax},
			{"Shadow", "Schattentropfen", drip, shadowDripPiece, shadowDripMax},
			{"Shadow", "Tentakel", smoke, shadowTentaclePiece, shadowTentacleMax},
			{"Shadow", "Dunkle Runen", rune, shadowRunePiece, shadowRuneMax},
		}
	}
}

// 2 Leere Augen: einzelnes Mandelauge mit dunkler Pupille, das sich mit der Stufe öffnet
func voidEye(c *auraCanvas, s auraSpot, d, sc, open float64) {
	p := auraSpot{p: s.out(d*sc, 0), n: s.n}
	c.emb(p, lensPts(18, 9*open), 0, 0, sc, false, 0.7)
	c.cut(polyAt(p, ellPts(4, 4*math.Min(1, open+0.3), 14), sc, false), 0.05)
	c.disc(p.out(1.2*sc, 1.2*sc), 1*sc, 0.8) // Glanzpunkt in der Pupille
}

func shadowEyePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	voidEye(c, midSpot(seg), 8, u, 0.55+0.09*float64(k))
}

func shadowEyeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { voidEye(c, s, 10, 1.4, 1) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { voidEye(c, s, 20, 0.7, 0.8) })
}

// 3 Schattentropfen: zähe Schattenmasse, aus der lange Tropfen nach innen fließen
func ooze(c *auraCanvas, s auraSpot, l, sc float64) {
	c.emb(s, ribbon([]pt{{0, 4}, {0, -l * 0.5}, {0, -l}}, func(t float64) float64 { return 5 - 2.5*t }), 0, 0, sc, false, 0.55)
	c.emb(s, ellPts(4, 5, 16), -l-2, 0, sc, false, 0.8)
}

func shadowDripPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.poly(band(seg, -1*u, func(t float64) float64 { return (5 + 2*math.Sin(t*math.Pi*2)) * u }), 0.45)
	n := 1 + (k+1)/3
	for i := 0; i < n; i++ {
		ooze(c, spotAt(seg, (float64(i)+0.5)/float64(n)), 8+5*float64((i+k)%3), u)
	}
}

func shadowDripMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, i int) {
		c.emb(s, ribbon([]pt{{0, 0}, {0, 10}, {0, 20 + 6*float64(i%2)}}, func(t float64) float64 { return 7 * (1 - t) }), 2, 0, 1, false, 0.6)
	})
}

// 4 Tentakel: dicke Fangarme, die sich nach außen einrollen; mit der Stufe länger und zahlreicher
func tentacle(c *auraCanvas, s auraSpot, l, sc, dir float64) {
	ctr := curl(l/10, dir*2.6, 10)
	c.emb(s, ribbon(ctr, func(t float64) float64 { return 11 * math.Pow(1-t, 0.7) }), -8, 0, sc, false, 0.65)
	for _, f := range []int{3, 5} { // Saugnäpfe als dunkle Punkte
		q := ctr[f]
		c.cut(polyAt(s, shift(ellPts(1.8, 1.8, 10), q.x, q.y-8), sc, false), 0.3)
	}
}

func shadowTentaclePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/4
	for i := 0; i < n; i++ {
		tentacle(c, spotAt(seg, (float64(i)+0.5)/float64(n)), 34+2*float64(k), u, sgn(i+k))
	}
}

func shadowTentacleMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { tentacle(c, s, 36, 1.05, sgn(i)) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.disc(s.out(6, 0), 4, 0.6) })
}

// 5 Dunkle Runen: Leere-Sichel, in deren Höhlung eine Rune steht
func voidRune(c *auraCanvas, s auraSpot, d, sc float64, glyph int) {
	p := s.out(d*sc, 0)
	c.moonDir(p, 17*sc, 11*sc, s.n, 0.65)
	c.line(auraSpot{p: s.out((d+8)*sc, 0), n: s.n}, glyphs[glyph%len(glyphs)], 0, 0.9*sc, false, 1.5, 0.85)
}

func shadowRunePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	voidRune(c, midSpot(seg), 6, u, k)
}

func shadowRuneMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, i int) { voidRune(c, s, 8, 1.4, i) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.moonDir(s.out(18, 0), 9, 6, s.n+math.Pi, 0.7) })
}
