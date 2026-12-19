package main

import (
	"math"
	"math/rand"
)

// Fel: fünf Motive (Teufelsflammen, Siegelpunkte, Teufelsketten, Brennende Augen, Risse); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.05, 0.5, 0.1}, rgb{0.3, 1, 0.2}, rgb{0.9, 1, 0.65}}
	deep := auraPalette{rgb{0.03, 0.4, 0.12}, rgb{0.15, 0.9, 0.35}, rgb{0.85, 1, 0.85}}
	lime := auraPalette{rgb{0.2, 0.55, 0.05}, rgb{0.65, 1, 0.1}, rgb{1, 1, 0.7}}
	auraStyleSets["Fel"] = func() []auraStyle {
		return []auraStyle{
			{"Fel", "Teufelsflammen", pal, motifFelPiece, motifFelMax},
			{"Fel", "Siegelpunkte", deep, felSigilPiece, felSigilMax},
			{"Fel", "Teufelsketten", pal, felChainPiece, felChainMax},
			{"Fel", "Brennende Augen", lime, felEyePiece, felEyeMax},
			{"Fel", "Risse", deep, felCrackPiece, felCrackMax},
		}
	}
}

// 2 Siegelpunkte: zerbrochenes Siegel, Ringbogen mit Lücke und drei Siegelpunkten; ab Stufe 4 schließt er sich
func brokenSigil(c *auraCanvas, s auraSpot, d, sc float64, k int) {
	p := s.out(d*sc, 0)
	gap := 1.4 - 0.25*float64(k) // Lücke im Ring (Bogenmaß), Stufe 5 fast geschlossen
	var arc []pt
	for i := 0; i <= 24; i++ {
		a := s.n + gap/2 + float64(i)/24*(2*math.Pi-gap)
		arc = append(arc, pt{p.x + math.Cos(a)*12*sc, p.y + math.Sin(a)*12*sc})
	}
	c.poly(ribbon(arc, constW(3*sc)), 0.65)
	for i := 0; i < 3; i++ {
		a := s.n + math.Pi + float64(i-1)*2*math.Pi/3
		c.disc(pt{p.x + math.Cos(a)*6*sc, p.y + math.Sin(a)*6*sc}, 2.4*sc, 0.9)
	}
}

func felSigilPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	brokenSigil(c, midSpot(seg), 14, u, k)
}

func felSigilMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { brokenSigil(c, s, 6, 1.3, auraSteps) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.emb(s, []pt{{-4, 0}, {0, 16}, {4, 0}}, 8, 0, 1, false, 0.8) })
}

// 3 Teufelsketten: hängende Kette aus Gliedern, die nach innen fällt und in einem Haken endet
func hangingChain(c *auraCanvas, s auraSpot, links int, sc float64) {
	for i := 0; i < links; i++ {
		y := -float64(i) * 12
		th := 2.2
		if i%2 == 1 { // Glied von der Kante: schmale Ellipse
			c.emb(s, lensPts(2.4, 8), y-4, math.Pi/2, sc, false, 0.8)
			continue
		}
		c.ellRing(polyAt(s, []pt{{0, y - 4}}, sc, false)[0], s.n, 8*sc, 5*sc, th*sc, 0.8)
	}
	end := -float64(links)*12 - 2
	c.emb(s, crescentPts(8, 8), end, math.Pi, sc, false, 0.8) // Haken
}

func felChainPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	hangingChain(c, spotAt(seg, 0.5), 1+k/2, u)
}

func felChainMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) {
		c.ellRing(s.out(14, 0), s.n, 9, 5, 2.4, 0.8) // großes Schlussglied nach außen
	})
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.emb(s, []pt{{-3, 0}, {0, 14}, {3, 0}}, 6, 0, 1, false, 0.8) })
}

// 4 Brennende Augen: Dämonenauge mit Schlitzpupille, Flammen schlagen oben aus dem Lid
func felEye(c *auraCanvas, s auraSpot, d, sc float64, flames int) {
	p := auraSpot{p: s.out(d*sc, 0), n: s.n}
	c.emb(p, lensPts(17, 8.5), 0, 0, sc, false, 0.7)
	c.cut(polyAt(p, lensPts(2.2, 7.5), sc, false), 0.05)
	for i := 0; i < flames; i++ {
		x := (float64(i) - float64(flames-1)/2) * 7
		c.emb(auraSpot{p: p.out(0, x*sc), n: s.n}, lobe(14, 3.5, 3.5, 2, flameProf), 6, 0, sc, false, 0.7)
	}
}

func felEyePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	felEye(c, midSpot(seg), 6, u, (k-1)/2+1)
}

func felEyeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { felEye(c, s, 8, 1.35, 3) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { flame(c, s.withOut(8), 0, 0.8) })
}

// 5 Risse: aufgerissener Boden, gezackter Spalt mit Abzweig, aus dem Felglut dringt
var crackBody = []pt{{-3, 0}, {3, 0}, {1, 8}, {5, 14}, {1, 22}, {2, 30}, {-1, 22}, {-3, 14}, {-1.5, 8}}

func felCrackPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	c.emb(s, crackBody, -10, 0.1*sgn(k), u*1.4, false, 0.8)
	if k >= 2 {
		c.emb(s, []pt{{-2, 0}, {2, 0}, {0.6, 16}}, 2, 0.9*sgn(k), u, false, 0.75)
	}
	if k >= 4 {
		c.emb(s, []pt{{-1.6, 0}, {1.6, 0}, {0.5, 13}}, 2, -0.9*sgn(k), u, false, 0.75)
	}
}

func felCrackMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) {
		c.emb(s, crackBody, -2, 0.15*sgn(i), 1.25, false, 0.8)
		c.disc(s.out(10, 0), 5, 0.4)
	})
}
