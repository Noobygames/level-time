package main

import (
	"math"
	"math/rand"
)

// Motive der Stapel-Auren (LT-778): Stil 1 jeder Schadensart ist ein Motiv mit Silhouette (gefüllte Körper aus
// aura_fill.go, dazu helle Linien als Kern). Stufe 1..5 baut das Motiv auf (mehr Stücke, größer, heller), Max bekommt ein
// eigenes Element. Maße in Pixeln bei Maßstab 1 im 256er Anker; Motive stehen auf dem Pfad, y der lokalen Formen zeigt nach außen.

var (
	crystalBody = []pt{{0, 0}, {-5, 6}, {-5, 22}, {0, 30}, {5, 22}, {5, 6}}
	flameBody   = lobe(28, 7, 6, 5, flameProf)
	flameCore   = lobe(16, 3.5, 3, 3, flameProf)
	leafBody    = lobe(20, 6, 4, 4, leafProf)
	petalBody   = lobe(9, 3, 3, 0, leafProf)
)

// spine: Linie entlang der Teilstrecke mit sanftem Schwung (Ranke, Kette)
func spine(seg []auraSpot, amp, waves float64) []pt {
	ph := seg[0].t * 31
	return along(seg, func(_ int, t float64) float64 { return amp * math.Sin(t*waves*math.Pi*2+ph) })
}

// --- Mond: Astrolabium-Ring mit Mondphasen ---

func motifMoonPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(1.3), 1.6, 0.55, 0.6)
	for _, f := range []float64{0.08, 0.92} { // Skalenstriche
		s := spotAt(seg, f)
		c.stroke([]pt{s.out(-5*u, 0), s.out(5*u, 0)}, constW(1.2), 1.4, 0.7, 0.6)
	}
	s := midSpot(seg)
	rad := 15 * u
	c.stroke(ringPts(s.p, rad, 36), constW(0.9), 1.2, 0.3, 0.3) // dunkle Seite als dünner Umriss
	c.moon(s.p, rad, 2*rad*(0.15+0.85*float64(k-1)/(auraSteps-1)), 1.1)
	if k >= 2 {
		lunarStar(c, spotAt(seg, 0.15).out((10+4*float64(k))*u, 0), 4*u+1, 0.9)
	}
}

func motifMoonMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for _, d := range []float64{-8, 8} {
		c.stroke(along(path, func(int, float64) float64 { return d }), constW(1.4), 1.8, 0.7, 0.6)
	}
	repeat(path, 6, 12, func(s auraSpot, _ int) { c.stroke([]pt{s.out(-8, 0), s.out(8, 0)}, constW(1.3), 1.5, 0.8, 0.6) })
	s := path[len(path)/2]
	c.stroke(ringPts(s.p, 20, 40), constW(1), 1.2, 0.4, 0.3)
	c.moon(s.p, 20, 40, 1.2) // Vollmond mit Hof
	c.disc(s.p, 26, 0.12)
	repeat(path, 6, 24, func(s auraSpot, _ int) { lunarStar(c, s.out(16, 0), 5, 1) })
}

// --- Natur: Ranke mit schiefen Blättern, Knospen und Blüten ---

func motifVinePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(spine(seg, 3*u, 1.5), constW(2.4*u), 3, 0.9, 0.7)
	n := 1 + k/3
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		side := sgn(i + k)
		a := side * (0.8 + 0.5*r.Float64())
		sc := u * (0.8 + 0.5*r.Float64())
		c.put(s, leafBody, a, sc*1.15, false, 0.7)
		c.line(s, []pt{{0, 2}, {0, 17}}, a, sc, false, 1, 0.9)
	}
	if k >= 3 { // Knospe am Ende der Teilstrecke
		s := seg[len(seg)-1]
		c.put(s, dropPts(3, 9), 0, u, false, 0.9)
		c.line(s, []pt{{0, 0}, {0, 6}}, 0, u, false, 1, 0.8)
	}
	if k == auraSteps {
		blossom(c, midSpot(seg).out(13*u, 0), midSpot(seg).n, u)
	}
}

// blossom: fünf Blütenblätter und eine helle Mitte
func blossom(c *auraCanvas, p pt, n, u float64) {
	s := auraSpot{p: p, n: n}
	for i := 0; i < 5; i++ {
		c.put(s, petalBody, float64(i)*2*math.Pi/5, u*1.1, false, 0.9)
	}
	c.disc(p, 3*u, 1.4)
}

func motifVineMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(spine(path, 4, 3), constW(3), 3.5, 0.7, 0.6)
	repeat(path, 8, 30, func(s auraSpot, i int) {
		a := sgn(i) * (0.8 + 0.5*r.Float64())
		c.put(s, leafBody, a, 1.2, false, 0.6)
		c.line(s, []pt{{0, 2}, {0, 17}}, a, 1.2, false, 1, 0.9)
	})
	repeat(path, 30, 60, func(s auraSpot, _ int) { blossom(c, s.out(14, 0), s.n, 1.3) })
}

// --- Frost: Eiskristalle mit Facetten ---

func crystal(c *auraCanvas, s auraSpot, a, sc, inten float64) {
	c.put(s, crystalBody, a, sc, false, inten*0.7)
	c.line(s, []pt{{0, 6}, {0, 27}}, a, sc, false, 1, inten)
	c.line(s, []pt{{-5, 6}, {0, 14}, {5, 6}}, a, sc, false, 1, inten*0.8)
}

func motifFrostPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(3*u), 4, 0.5, 0.5) // Eiskruste
	s := midSpot(seg)
	crystal(c, s, 0, u*1.1, 1)
	if k >= 2 {
		crystal(c, spotAt(seg, 0.2), -0.6, u*0.75, 0.9)
	}
	if k >= 3 {
		crystal(c, spotAt(seg, 0.8), 0.6, u*0.75, 0.9)
	}
	if k >= 4 {
		crystal(c, spotAt(seg, 0.5), 0.95, u*0.5, 0.8)
	}
	if k >= 5 {
		crystal(c, spotAt(seg, 0.5), -0.95, u*0.5, 0.8)
	}
}

func motifFrostMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 4, 30, func(s auraSpot, i int) { crystal(c, s, sgn(i)*0.35, 0.8+0.3*float64(i%3), 1) })
	s := path[len(path)/2] // sechsarmige Schneeflocke
	for i := 0; i < 6; i++ {
		c.put(s, crystalBody, float64(i)*math.Pi/3, 0.85, false, 0.9)
	}
	c.disc(s.p, 5, 1.2)
}

// --- Arkan: Runenkreis mit Glyphen ---

// glyph: sechs verschiedene Rune aus Strichen, lokal 10 x 14
var glyphs = [][]pt{
	{{0, 0}, {0, 14}, {6, 8}, {0, 8}},
	{{-5, 0}, {0, 14}, {5, 0}, {0, 6}},
	{{-5, 14}, {5, 14}, {-5, 0}, {5, 0}},
	{{-5, 7}, {5, 7}, {0, 14}, {0, 0}},
	{{-4, 0}, {-4, 14}, {4, 7}, {-4, 7}},
	{{0, 0}, {-5, 7}, {0, 14}, {5, 7}, {0, 0}},
}

func motifArcanePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	for _, d := range []float64{-7, 7} {
		c.stroke(along(seg, func(int, float64) float64 { return d * u }), constW(1.3), 1.6, 0.8, 0.6)
	}
	n := 1 + k/3
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		plate := []pt{{-8, -8}, {8, -8}, {8, 8}, {-8, 8}}
		c.put(s, plate, math.Pi/4, u, false, 0.3) // Plättchen als Körper
		c.line(auraSpot{p: s.p, n: s.n}, glyphs[(i+k)%len(glyphs)], 0, 1.1*u, false, 1.3, 0.8)
		c.stroke(polyAt(s, []pt{{0, -3}, {0, -1}}, 1, false), constW(1), 1, 0.5, 0.5)
	}
}

func motifArcaneMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	for _, d := range []float64{-10, 10} {
		c.stroke(along(path, func(int, float64) float64 { return d }), constW(1.5), 2, 0.9, 0.6)
	}
	repeat(path, 10, 34, func(s auraSpot, i int) {
		c.put(s, []pt{{-9, -9}, {9, -9}, {9, 9}, {-9, 9}}, math.Pi/4, 1, false, 0.7)
		c.line(s, glyphs[i%len(glyphs)], 0, 1, false, 1.8, 1.2)
	})
	s := path[len(path)/2] // Sigille: Sechszack in der Mitte
	for i := 0; i < 6; i++ {
		c.line(s, []pt{{0, 0}, {0, 24}}, float64(i)*math.Pi/3, 1, false, 2, 1)
	}
}

// --- Feuer: Flammenzungen ---

func flame(c *auraCanvas, s auraSpot, a, sc float64) {
	c.put(s, flameBody, a, sc, true, 0.85)
	c.put(s, flameCore, a, sc, true, 0.9)
}

func motifFirePiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(4*u), 5, 0.45, 0.5) // Glutbett
	n := 1 + k/2
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		flame(c, s, sgn(i)*0.18*float64(i), u*(1.15-0.2*float64(i%2)))
	}
	if k >= 3 {
		for i := 0; i < k-2; i++ {
			c.dot(spotAt(seg, 0.2+0.3*float64(i)).out(6*u+r.Float64()*8, 0), 1.3, 1)
		}
	}
}

func motifFireMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 3, 30, func(s auraSpot, i int) { flame(c, s, sgn(i)*0.2, 1+0.45*float64(i%3)/2) })
	repeat(path, 9, 17, func(s auraSpot, _ int) { c.dot(s.out(8+r.Float64()*20, 0), 1.6, 1) })
}

// --- Heilig: Strahlenkranz und Sternspitzen ---

var (
	rayBody  = lobe(30, 3.5, 3.5, 0, thornProf)
	starBody = []pt{{0, 14}, {3, 3}, {14, 0}, {3, -3}, {0, -14}, {-3, -3}, {-14, 0}, {-3, 3}}
)

func motifHolyPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(2.4*u), 3, 0.8, 0.8) // Heiligenschein
	n := 3 + k/2
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		sc := u * (0.55 + 0.35*float64(i%2))
		c.put(s, rayBody, 0, sc, false, 0.85)
	}
	s := midSpot(seg)
	c.put(s.withOut(14*u), starBody, 0, u*(0.9+0.15*float64(k)/auraSteps), false, 1)
}

// withOut: Spot um d nach außen verschoben
func (s auraSpot) withOut(d float64) auraSpot { s.p = s.out(d, 0); return s }

func motifHolyMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, lunarZero), constW(3), 3.5, 0.6, 0.6)
	repeat(path, 2, 20, func(s auraSpot, i int) { c.put(s, rayBody, 0, 0.7+0.5*float64(i%2), false, 0.65) })
	repeat(path, 14, 40, func(s auraSpot, _ int) { c.put(s.withOut(16), starBody, 0, 1.5, false, 1.1) })
}

// --- Schatten: Rauchfetzen mit Augen ---

// wisp: Rauchfahne, die sich nach außen schlängelt und dünn ausläuft
func wisp(s auraSpot, l, amp, ph float64) []pt {
	pts := make([]pt, 12)
	for i := range pts {
		t := float64(i) / 11
		pts[i] = s.out(l*t, amp*t*math.Sin(t*4+ph))
	}
	return pts
}

func eyes(c *auraCanvas, s auraSpot, sc float64) {
	for _, dx := range []float64{-5, 5} {
		c.put(s, []pt{{dx - 5, 0}, {dx, 3.5}, {dx + 5, 0}, {dx, -3.5}}, 0, sc, false, 1.5)
	}
}

func motifShadowPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	n := 1 + k/2
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		w := wisp(s, (30+8*r.Float64())*u, 9*u, r.Float64()*6)
		c.stroke(w, func(t float64) float64 { return (9 - 7*t) * u }, 9*u, 0.75, 0.25)
		if k >= 2 && i == n-1 || k == 1 {
			e := w[len(w)-2]
			eyes(c, auraSpot{p: e, n: s.n}, u*2.8)
		}
	}
}

func motifShadowMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 5, 26, func(s auraSpot, _ int) {
		w := wisp(s, 28+10*r.Float64(), 10, r.Float64()*6)
		c.stroke(w, func(t float64) float64 { return 8 - 6*t }, 9, 0.8, 0.2)
	})
	s := path[len(path)/2]
	eyes(c, s.withOut(14), 1.8) // großes Augenpaar
}

// --- Fel: grüne Ketten und Flammen ---

func motifFelPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	step := max(2, int(12*u)) // Kettenglieder im Abstand von etwa 12 Pfadpunkten
	for i := 0; i+step < len(seg); i += step {
		s := seg[i+step/2]
		wid := 6.5 * u // abwechselnd Glied von vorn (breit) und von der Kante (schmal)
		if (i/step)%2 == 1 {
			wid = 2.2 * u
		}
		c.stroke(linkPts(s, 7.5*u, wid), constW(1.9), 2.4, 1, 0.8)
	}
	if k >= 2 {
		flameN := k - 1
		for i := 0; i < flameN; i++ {
			s := spotAt(seg, (float64(i)+0.5)/float64(flameN))
			flame(c, s.withOut(6*u), 0, u*0.9)
		}
	}
}

// linkPts: Kettenglied als geschlossenes Oval (halbe Länge a entlang der Tangente, halbe Breite b)
func linkPts(s auraSpot, a, b float64) []pt {
	pts := make([]pt, 25)
	tan := s.tangent()
	for i := range pts {
		t := 2 * math.Pi * float64(i) / 24
		x, y := math.Cos(t)*a, math.Sin(t)*b
		pts[i] = pt{s.p.x + math.Cos(tan)*x + math.Cos(s.n)*y, s.p.y + math.Sin(tan)*x + math.Sin(s.n)*y}
	}
	return pts
}

func motifFelMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	repeat(path, 3, 20, func(s auraSpot, i int) {
		wid := 7.0
		if i%2 == 1 {
			wid = 2.4
		}
		c.stroke(linkPts(s, 8.5, wid), constW(2.2), 2.8, 1, 0.8)
	})
	repeat(path, 6, 28, func(s auraSpot, i int) { flame(c, s.withOut(8), 0, 0.9+0.3*float64(i%2)) })
}

// --- Blut: Tropfen und Dornen ---

func motifBloodPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(2.2*u), 3, 0.7, 0.5) // Ranke
	nt := 1 + k/3
	for i := 0; i < nt; i++ { // Dornen, schief zu einer Seite
		s := spotAt(seg, (float64(i)+0.3)/float64(nt))
		c.put(s, lobe(16, 4, 4, 5*sgn(i), thornProf), 0, u*(0.8+0.4*r.Float64()), false, 0.95)
	}
	nd := 1 + (k+1)/3
	for i := 0; i < nd; i++ { // Tropfen: Spitze oben, hängen unter der Ranke
		s := spotAt(seg, (float64(i)+0.7)/float64(nd))
		sc := u * (0.8 + 0.5*r.Float64())
		c.put(s.withOut(-3*u), rot(dropPts(7, 18), math.Pi), 0, sc*1.2, true, 0.95)
		c.disc(pt{s.p.x - 2*sc, s.p.y + 4*sc}, 1.6*sc, 0.9) // Glanzpunkt
	}
}

func motifBloodMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, lunarZero), constW(3.4), 4, 0.9, 0.6)
	repeat(path, 4, 30, func(s auraSpot, i int) { c.put(s, lobe(20, 5, 5, 6*sgn(i), thornProf), 0, 1, false, 1) })
	repeat(path, 9, 24, func(s auraSpot, _ int) {
		c.put(s.withOut(-3), rot(dropPts(8, 20), math.Pi), 0, 1.2, true, 1)
	})
}

// --- Blitz: Sturmkrone aus gegabelten Blitzen ---

// bolt: gezackter Blitz von s nach außen; liefert die Punkte, damit Gabeln abzweigen können
func bolt(r *rand.Rand, s auraSpot, l, amp float64) []pt {
	pts := []pt{s.p}
	for i := 1; i <= 5; i++ {
		pts = append(pts, s.out(l*float64(i)/5, (r.Float64()-0.5)*2*amp))
	}
	return pts
}

func motifStormPiece(c *auraCanvas, r *rand.Rand, seg []auraSpot, k int) {
	u := c.unit(k)
	c.stroke(along(seg, lunarZero), constW(2.5*u), 3, 0.7, 0.5) // Wolkenband
	n := 1 + (k+1)/2
	for i := 0; i < n; i++ {
		s := spotAt(seg, (float64(i)+0.5)/float64(n))
		b := bolt(r, s, (24+6*r.Float64())*u, 6*u)
		c.stroke(b, taper2(4.2*u), 5*u, 1, 1)
		if k >= 2 { // Gabel
			j := 2 + i%2
			f := []pt{b[j], {b[j].x + (b[j+1].x-b[j].x)*0.4 + sgn(i)*10*u, b[j].y + (b[j+1].y-b[j].y)*0.4}, {b[j].x + sgn(i)*16*u, b[j].y - 4*u}}
			c.stroke(f, taper2(2.6*u), 3*u, 0.9, 1)
		}
	}
}

func motifStormMax(c *auraCanvas, r *rand.Rand, path []auraSpot) {
	c.stroke(along(path, lunarZero), constW(4), 4.5, 0.9, 0.6)
	repeat(path, 3, 28, func(s auraSpot, i int) {
		b := bolt(r, s, 32+10*float64(i%3), 7)
		c.stroke(b, taper2(5), 6, 1, 1)
		f := []pt{b[2], {b[2].x + sgn(i)*12, b[2].y - 2}, {b[2].x + sgn(i)*18, b[2].y - 12}}
		c.stroke(f, taper2(3), 3.5, 0.9, 1)
	})
}
