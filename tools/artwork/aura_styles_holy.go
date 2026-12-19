package main

import (
	"math"
	"math/rand"
)

// Heilig: fünf Motive (Strahlenkranz, Heiligenschein, Kreuzsiegel, Federschwingen, Lichtsäulen); Stil 1 in aura_motifs.go
func init() {
	gold := auraPalette{rgb{0.9, 0.65, 0.2}, rgb{1, 0.88, 0.5}, rgb{1, 1, 0.95}}
	pale := auraPalette{rgb{0.95, 0.8, 0.4}, rgb{1, 0.95, 0.7}, rgb{1, 1, 1}}
	sky := auraPalette{rgb{0.55, 0.65, 0.95}, rgb{0.85, 0.92, 1}, rgb{1, 1, 1}}
	auraStyleSets["Holy"] = func() []auraStyle {
		return []auraStyle{
			{"Holy", "Strahlenkranz", gold, motifHolyPiece, motifHolyMax},
			{"Holy", "Heiligenschein", pale, holyHaloPiece, holyHaloMax},
			{"Holy", "Kreuzsiegel", gold, holySealPiece, holySealMax},
			{"Holy", "Federschwingen", sky, holyFeatherPiece, holyFeatherMax},
			{"Holy", "Lichtsäulen", pale, holyPillarPiece, holyPillarMax},
		}
	}
}

// 2 Heiligenschein: Sonnenscheibe mit dunklem Ring und Strahlenkranz; Strahlen kommen mit der Stufe dazu
func sunDisc(c *auraCanvas, s auraSpot, d, sc float64, rays int) {
	center := auraSpot{p: s.out(d*sc, 0), n: s.n}
	c.disc(center.p, 6*sc, 0.9)
	c.annulus(center.p, 8.5*sc, 10*sc, 0.6)
	for i := 0; i < rays; i++ {
		a := float64(i) * 2 * math.Pi / float64(rays)
		c.emb(center, []pt{{-2.2, 12}, {0, 19}, {2.2, 12}}, 0, a, sc, false, 0.8)
	}
}

func holyHaloPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	sunDisc(c, midSpot(seg), 13, u*0.95, 4+2*((k-1)/2))
}

func holyHaloMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { sunDisc(c, s, 4, 1.3, 12) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.emb(s, []pt{{-3, 0}, {0, 18}, {3, 0}}, 4, 0, 1, false, 0.7) })
}

// 3 Kreuzsiegel: Tatzenkreuz (Arme an den Enden breit) mit Ring dahinter ab Stufe 3
var pattee = []pt{{-2.5, 3}, {-6, 14}, {6, 14}, {2.5, 3}}

func crossSeal(c *auraCanvas, s auraSpot, d, sc float64, ring bool) {
	center := auraSpot{p: s.out(d*sc, 0), n: s.n}
	for i := 0; i < 4; i++ {
		c.emb(center, pattee, 0, float64(i)*math.Pi/2, sc, false, 0.75)
	}
	c.disc(center.p, 3.4*sc, 0.75)
	if ring {
		c.annulus(center.p, 9*sc, 10.4*sc, 0.45)
	}
}

func holySealPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	crossSeal(c, midSpot(seg), 13, u, k >= 3)
}

func holySealMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { crossSeal(c, s, 5, 1.4, true) })
	repeat(path, 20, 60, func(s auraSpot, _ int) { c.put(s.withOut(14), starBody, 0, 0.8, false, 0.9) })
}

// 4 Federschwingen: Flügel aus gestaffelten Schwungfedern, der sich mit der Stufe öffnet
var wingFeather = lobe(26, 3.5, 3.5, 0, func(t float64) float64 { return math.Pow(math.Sin(math.Pi*math.Min(1, t*1.1)), 0.5) })

func wing(c *auraCanvas, s auraSpot, n int, sc, dir float64) {
	for i := 0; i < n; i++ {
		a := dir * (0.25 + 0.3*float64(i))
		l := 1 - 0.1*float64(i)
		c.emb(auraSpot{p: s.out(0, -dir*3*float64(i)*sc), n: s.n}, wingFeather, -2, a, sc*l, false, 0.55)
	}
	c.emb(s, lensPts(7, 4), 2, 0, sc, false, 0.6) // Flügelbug
}

func holyFeatherPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	wing(c, midSpot(seg), 2+(k-1)/2, u*1.3, 1)
}

func holyFeatherMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, i int) { wing(c, s, 4, 1.2, sgn(i)) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.put(s.withOut(12), starBody, 0, 0.6, false, 0.9) })
}

// 5 Lichtsäulen: Kelch, aus dem eine Lichtsäule nach außen steigt; die Säule wächst mit der Stufe
var chalice = []pt{{-9, 16}, {9, 16}, {6, 9}, {1.5, 6}, {1.5, 2}, {5, 0}, {-5, 0}, {-1.5, 2}, {-1.5, 6}, {-6, 9}}

func holyPillarPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	c.emb(s, chalice, -14, 0, u*1.45, false, 0.75)
	h := 4 + 2*float64(k)
	c.emb(s, []pt{{-4.5, 12}, {4.5, 12}, {2.5, 12 + h}, {-2.5, 12 + h}}, -14, 0, u*1.45, false, 0.55)
}

func holyPillarMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) {
		c.emb(s, chalice, -4, 0, 1.25, false, 0.75)
		c.emb(s, []pt{{-5, 12}, {5, 12}, {3, 30}, {-3, 30}}, -4, 0, 1.25, false, 0.6)
	})
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.put(s.withOut(14), starBody, 0, 0.7, false, 0.9) })
}
