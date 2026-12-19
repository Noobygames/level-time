package main

import (
	"math"
	"math/rand"
)

// Blitz: fünf Motive (Kettenblitz, Kugelblitz, Zackenkrone, Totem-Runen, Sturmband); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.25, 0.45, 1}, rgb{0.55, 0.75, 1}, rgb{1, 1, 1}}
	teal := auraPalette{rgb{0.1, 0.6, 0.9}, rgb{0.45, 0.95, 1}, rgb{0.95, 1, 1}}
	violet := auraPalette{rgb{0.45, 0.3, 1}, rgb{0.7, 0.6, 1}, rgb{1, 0.97, 1}}
	auraStyleSets["Lightning"] = func() []auraStyle {
		return []auraStyle{
			{"Lightning", "Kettenblitz", pal, motifStormPiece, motifStormMax},
			{"Lightning", "Kugelblitz", teal, orbPiece, orbMax},
			{"Lightning", "Zackenkrone", pal, spikePiece, spikeMax},
			{"Lightning", "Totem-Runen", violet, totemPiece, totemMax},
			{"Lightning", "Sturmband", teal, cloudPiece, cloudMax},
		}
	}
}

// boltGlyph: gefüllter Blitz (Zickzack-Keil), Wurzel bei y = 0, Spitze bei y = 26
var boltGlyph = []pt{{-4, 0}, {4, 0}, {1.5, 10}, {6, 10}, {-3, 26}, {-0.5, 14}, {-5.5, 14}}

// 2 Kugelblitz: Kugel mit dunklem Spalt zum Hof, aus dem kurze Bögen springen
func ballLightning(c *auraCanvas, r *rand.Rand, s auraSpot, d, sc float64, arcs int) {
	p := s.out(d*sc, 0)
	c.disc(p, 6*sc, 0.85)
	c.annulus(p, 9*sc, 10.5*sc, 0.55)
	for i := 0; i < arcs; i++ {
		a := s.n + (float64(i)-float64(arcs-1)/2)*1.1
		from := auraSpot{p: pt{p.x + math.Cos(a)*10*sc, p.y + math.Sin(a)*10*sc}, n: a}
		c.stroke(bolt(r, from, 10*sc, 3*sc), taper2(1.8*sc+0.4), 2*sc+0.5, 0.9, 1)
	}
}

func orbPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	ballLightning(c, r, midSpot(seg), 12, u, 1+k/2)
}

func orbMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { ballLightning(c, r, s, 18, 1.2, 4) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.disc(s.out(22, 0), 3, 0.9) })
}

// 3 Zackenkrone: gezackter Kronreif, die Mittelzacke trägt ab Stufe 3 einen Stein
func crownSpikes(n int, low, high float64) func(t float64) float64 {
	return func(t float64) float64 {
		f := math.Abs(math.Mod(t*float64(n), 1)*2 - 1) // 1 an den Zacken-Enden, 0 an der Spitze
		peak := high
		if n > 2 && int(t*float64(n)) != n/2 {
			peak = high * 0.65
		}
		return low + (peak-low)*(1-f)
	}
}

func spikePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.poly(band(seg, -1.5*u, crownSpikes(3, 2*u, 30*u)), 0.55)
	if k >= 3 {
		c.emb(midSpot(seg), []pt{{0, -4.5}, {4.5, 0}, {0, 4.5}, {-4.5, 0}}, 34, 0, u*0.9, false, 1)
	}
}

func spikeMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, _ int) {
		c.emb(s, []pt{{-5, 4}, {0, 30}, {5, 4}}, 0, 0, 1, false, 0.6)
		c.emb(s, []pt{{0, -3.5}, {3.5, 0}, {0, 3.5}, {-3.5, 0}}, 34, 0, 1, false, 0.9)
	})
}

// 4 Totem-Runen: Totempfahl mit breitem Kopf und Augen, Funken springen vom Kopf
var (
	totemPole = []pt{{-3.5, 0}, {3.5, 0}, {3.5, 14}, {7, 14}, {7, 26}, {-7, 26}, {-7, 14}, {-3.5, 14}}
	totemWing = []pt{{7, 24}, {15, 28}, {7, 16}}
)

func totem(c *auraCanvas, s auraSpot, sc float64, sparks int) {
	c.emb(s, totemPole, -4, 0, sc, false, 0.6)
	c.emb(s, totemWing, -4, 0, sc, false, 0.6)
	c.emb(s, mirrorX(totemWing), -4, 0, sc, false, 0.6)
	for _, x := range []float64{-3, 3} { // Augen als dunkle Schlitze
		c.cut(polyAt(s, shift(lensPts(1.8, 1.2), x, 16), sc, false), 0.1)
	}
	for i := 0; i < sparks; i++ {
		a := float64(i)/float64(max(1, sparks-1))*2 - 1
		c.emb(auraSpot{p: s.out(28*sc, 14*a*sc), n: s.n}, starPts(4, 4.5, 1.2), 0, 0, sc, false, 0.9)
	}
}

func mirrorX(pts []pt) []pt {
	out := make([]pt, len(pts))
	for i, p := range pts {
		out[i] = pt{-p.x, p.y}
	}
	return out
}

func totemPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	totem(c, midSpot(seg), u*1.15, (k+1)/2)
}

func totemMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.emb(s, boltGlyph, 4, 0, 1, false, 0.85) })
	repeat(path, 20, 40, func(s auraSpot, _ int) { c.emb(s, starPts(4, 6, 1.5), 30, 0, 1, false, 0.9) })
}

// 5 Sturmband: Gewitterwolke aus drei Bauschen, aus der ein gefüllter Blitz nach außen schlägt
func cloud(c *auraCanvas, s auraSpot, sc, inten float64) {
	for _, q := range []pt{{-7, 0}, {0, 3}, {7, 0}} {
		c.disc(s.out(q.y*sc, q.x*sc), 5*sc, inten)
	}
}

func cloudPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	cloud(c, s, u, 0.4)
	if k >= 2 {
		c.emb(s, boltGlyph, 7, 0.15*sgn(k), u*(0.95+0.05*float64(k)), false, 1.1)
	}
}

func cloudMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) {
		cloud(c, s, 0.9, 0.35)
		c.emb(s, boltGlyph, 6, 0.2*sgn(i), 1.15, false, 1.1)
	})
}
