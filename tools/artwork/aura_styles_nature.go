package main

import (
	"math"
	"math/rand"
)

// Natur: fünf Motive (Rankenwuchs, Dornenring, Blütenkranz, Windblätter, Irrlichter); Stil 1 in aura_motifs.go
func init() {
	green := auraPalette{rgb{0.1, 0.55, 0.12}, rgb{0.4, 0.85, 0.25}, rgb{0.9, 1, 0.7}}
	thorn := auraPalette{rgb{0.25, 0.5, 0.08}, rgb{0.65, 0.85, 0.2}, rgb{1, 1, 0.75}}
	bloom := auraPalette{rgb{0.75, 0.3, 0.45}, rgb{1, 0.65, 0.65}, rgb{1, 1, 0.85}}
	wind := auraPalette{rgb{0.1, 0.5, 0.35}, rgb{0.5, 0.95, 0.6}, rgb{0.95, 1, 0.9}}
	wisp := auraPalette{rgb{0.15, 0.55, 0.3}, rgb{0.6, 1, 0.5}, rgb{1, 1, 0.8}}
	auraStyleSets["Nature"] = func() []auraStyle {
		return []auraStyle{
			{"Nature", "Rankenwuchs", green, motifVinePiece, motifVineMax},
			{"Nature", "Dornenring", thorn, natureThornPiece, natureThornMax},
			{"Nature", "Blütenkranz", bloom, natureBloomPiece, natureBloomMax},
			{"Nature", "Windblätter", wind, natureWindPiece, natureWindMax},
			{"Nature", "Irrlichter", wisp, natureWispPiece, natureWispMax},
		}
	}
}

// 2 Dornenring: knorriger Ast mit großen Hakendornen nach beiden Seiten und Knoten
var hookThorn = lobe(18, 4.5, 3, 7, thornProf)

func natureThornPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.poly(band(seg, -2*u, func(t float64) float64 { return (2 + 1.5*math.Sin(t*math.Pi*3)) * u }), 0.6) // Ast
	n := 1 + (k+1)/3
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		c.emb(s, hookThorn, 2, 0, u*(1+0.15*float64(i%2)), false, 0.75)
		c.emb(s, mirrorX(hookThorn), -2, math.Pi, u*0.7, false, 0.7) // kleiner Dorn nach innen
	}
	c.disc(spotAt(seg, 0.02).p, 3.2*u, 0.7) // Knoten am Anfang
}

func natureThornMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, i int) {
		c.emb(s, lobe(26, 5, 3.5, 9*sgn(i), thornProf), 2, 0, 1, false, 0.7)
	})
}

// 3 Blütenkranz: Blüte über einem Blattpaar; Stufe 1 Knospe, ab Stufe 2 offen, wächst mit der Stufe
func natureBloomPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	for _, a := range []float64{1.1, -1.1} {
		c.put(s, leafBody, a, u*0.9, false, 0.5)
	}
	if k == 1 {
		c.emb(s, dropPts(4, 12), 6, 0, u*1.2, false, 0.9)
		return
	}
	blossom(c, s.out(14*u, 0), s.n, u*(0.95+0.08*float64(k)))
}

func natureBloomMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) { blossom(c, s.out(20, 0), s.n, 1.5) })
	repeat(path, 0, 40, func(s auraSpot, i int) { c.put(s, leafBody, sgn(i)*0.9, 1.1, false, 0.5) })
}

// 4 Windblätter: wirbelnde Blätter mit dunkler Mittelrippe und einem Windbogen
var windLeaf = lensPts(13, 6)

func tumbleLeaf(c *auraCanvas, s auraSpot, d, along, a, sc float64) {
	p := auraSpot{p: s.out(d*sc, along*sc), n: s.n}
	c.emb(p, windLeaf, 0, a, sc, false, 0.65)
	c.cut(polyAt(p, rot([]pt{{-11, 0.6}, {11, 0.6}, {11, -0.6}, {-11, -0.6}}, a), sc, false), 0.35)
	c.emb(p, rot([]pt{{-13, -1}, {-18, 0}, {-13, 1}}, a), 0, 0, sc, false, 0.6) // Stiel
}

func natureWindPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	c.stroke(along(seg, func(_ int, t float64) float64 { return (4 + 8*math.Sin(t*math.Pi)) * u }), taper(1.4*u+0.3), 2*u+0.5, 0.55, 0.6)
	tumbleLeaf(c, s, 14, -4, 0.5+0.4*float64(k), u)
	if k >= 3 {
		tumbleLeaf(c, s, 4, 14, -0.7, u*0.75)
	}
}

func natureWindMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { tumbleLeaf(c, s, 18, 0, 1.2*sgn(i), 1.3) })
	repeat(path, 0, 40, func(s auraSpot, i int) { tumbleLeaf(c, s, 8, 0, 0.3, 0.9) })
}

// 5 Irrlichter: schwebende Flammentropfen, deren Spitze sich zur Seite dreht, mit hellem Kern
func wispLight(c *auraCanvas, s auraSpot, d, sc, lean float64) {
	c.emb(s, lobe(20, 6, 6, 7*lean, flameProf), d, 0, sc, false, 0.5)
	c.disc(s.out((d+5)*sc, 0), 3.2*sc, 1)
}

func natureWispPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		wispLight(c, spotAt(seg, (float64(i)+0.5)/float64(n)), 2+5*float64(i%2), u*(1.35-0.2*float64(i%2)), sgn(i+k))
	}
}

func natureWispMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { wispLight(c, s, 4, 1.4, sgn(i)) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.disc(s.out(16, 0), 2.5, 0.9) })
}
