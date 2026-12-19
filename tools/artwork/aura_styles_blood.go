package main

import (
	"math"
	"math/rand"
)

// Blut: fünf Motive (Blutstropfen, Klingenhiebe, Pulsadern, Dornenranke, Tropfenring); Stil 1 in aura_motifs.go
func init() {
	pal := auraPalette{rgb{0.55, 0.03, 0.05}, rgb{0.9, 0.15, 0.15}, rgb{1, 0.85, 0.85}}
	dark := auraPalette{rgb{0.4, 0.02, 0.04}, rgb{0.75, 0.08, 0.1}, rgb{1, 0.7, 0.65}}
	bright := auraPalette{rgb{0.7, 0.05, 0.1}, rgb{1, 0.25, 0.2}, rgb{1, 0.9, 0.85}}
	auraStyleSets["Blood"] = func() []auraStyle {
		return []auraStyle{
			{"Blood", "Blutstropfen", pal, motifBloodPiece, motifBloodMax},
			{"Blood", "Klingenhiebe", bright, bloodSlashPiece, bloodSlashMax},
			{"Blood", "Pulsadern", dark, bloodVeinPiece, bloodVeinMax},
			{"Blood", "Dornenranke", dark, bloodThornPiece, bloodThornMax},
			{"Blood", "Tropfenring", pal, bloodBeadPiece, bloodBeadMax},
		}
	}
}

// 2 Klingenhiebe: Krallenspuren aus parallelen Sichel-Hieben, je Stufe einer mehr (bis drei)
func claw(c *auraCanvas, s auraSpot, n int, sc float64) {
	for i := 0; i < n; i++ {
		x := (float64(i) - float64(n-1)/2) * 8
		c.emb(auraSpot{p: s.out(0, x*sc), n: s.n}, crescentPts(17, 6), 12, math.Pi/2-0.5, sc, false, 0.9)
	}
}

func bloodSlashPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	claw(c, midSpot(seg), min(3, 1+k/2), u)
}

func bloodSlashMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) { claw(c, s, 4, 1.15) })
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.put(s, rot(dropPts(4, 11), math.Pi), 0, 1, true, 0.9) })
}

// 3 Pulsadern: Herz, aus dem Adern verzweigen; die Adern wachsen mit der Stufe
var heart = func() []pt {
	var pts []pt
	for i := 0; i < 32; i++ {
		t := float64(i) / 32 * 2 * math.Pi
		x := 16 * math.Pow(math.Sin(t), 3)
		y := 13*math.Cos(t) - 5*math.Cos(2*t) - 2*math.Cos(3*t) - math.Cos(4*t)
		pts = append(pts, pt{x * 0.85, y * 0.85})
	}
	return pts
}()

func bloodVeinPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	s := midSpot(seg)
	c.emb(s, heart, 6, 0, u*(0.8+0.05*float64(k)), false, 0.75)
	for i, side := range []float64{-1, 1} { // Adern zu den Enden der Teilstrecke
		if k < 2+i {
			continue
		}
		end := spotAt(seg, 0.5+side*0.45)
		vein := []pt{s.out(6*u, 0), s.out(4*u, side*10*u), end.out((2+2*side)*u, 0)}
		c.poly(ribbon(vein, func(t float64) float64 { return (3.2 - 2.2*t) * u }), 0.6)
	}
}

func bloodVeinMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 40, 60, func(s auraSpot, _ int) { c.emb(s, heart, 8, 0, 1.2, false, 0.8) })
	repeat(path, 20, 60, func(s auraSpot, i int) {
		c.poly(ribbon([]pt{s.out(0, 0), s.out(10, 4*sgn(i)), s.out(22, -2*sgn(i))}, func(t float64) float64 { return 4 - 3*t }), 0.6)
	})
}

// 4 Dornenranke: zwei verdrillte Ranken (Stacheldraht) mit spitzen Dornen an den Kreuzungen
func bloodThornPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	for _, ph := range []float64{0, math.Pi} {
		c.poly(ribbon(along(seg, func(_ int, t float64) float64 { return 5 * u * math.Sin(t*2*math.Pi+ph) }), constW(2.2*u)), 0.6)
	}
	for i, f := range []float64{0.25, 0.75} {
		if k < 2 && i == 1 {
			continue
		}
		s := spotAt(seg, f)
		c.emb(s, []pt{{-3, 0}, {0, 14 + float64(k)}, {3, 0}}, 1, 0, u, false, 0.85)
		c.emb(s, []pt{{-2.5, 0}, {0, 10}, {2.5, 0}}, -1, math.Pi, u, false, 0.8)
	}
}

func bloodThornMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 10, 20, func(s auraSpot, i int) {
		c.emb(s, []pt{{-4, 0}, {0, 22 + 6*float64(i%2)}, {4, 0}}, 4, 0, 1, false, 0.75)
	})
}

// 5 Tropfenring: Perlenschnur aus Blutperlen, die nach innen in einen Tropfen ausläuft
func beadString(c *auraCanvas, s auraSpot, beads int, sc float64) {
	y := 8.0
	for i := 0; i < beads; i++ {
		rad := 6.5 - 1*float64(i)
		c.emb(s, ellPts(rad, rad, 16), y, 0, sc, false, 0.85)
		y -= 2*rad + 2
	}
	c.emb(s, rot(dropPts(4.5, 13), math.Pi), y-2, 0, sc, false, 0.85)
}

func bloodBeadPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	beadString(c, midSpot(seg), 1+(k-1)/2, u)
}

func bloodBeadMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 20, 40, func(s auraSpot, _ int) {
		c.emb(s, ellPts(6, 6, 20), 16, 0, 1, false, 0.9)
		c.emb(s, rot(dropPts(4, 12), 0), 22, 0, 1, false, 0.85)
	})
	repeat(path, 0, 40, func(s auraSpot, _ int) { c.emb(s, ellPts(3, 3, 14), 10, 0, 1, false, 0.8) })
}
