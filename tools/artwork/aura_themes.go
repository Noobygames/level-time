package main

import (
	"math"
	"math/rand"
)

const (
	auraInner = 62.0 // innerster Radius der Motive: darin steht der Charakter
	auraOuter = 120.0
)

func sgn(slot int) float64 { return float64(slot%2)*2 - 1 }

func auraThemes() []auraTheme {
	zero := func(int, *rand.Rand) float64 { return 0 }
	return []auraTheme{
		{"Lightning", auraPalette{rgb{0.25, 0.45, 1}, rgb{0.55, 0.75, 1}, rgb{1, 1, 1}}, motifLightning,
			func(i int, r *rand.Rand) float64 { return (r.Float64() - 0.5) * 9 }, 72},
		{"Fire", auraPalette{rgb{0.9, 0.1, 0}, rgb{1, 0.33, 0.02}, rgb{1, 0.9, 0.4}}, motifFire,
			func(i int, r *rand.Rand) float64 { return 5 * math.Sin(float64(i)*0.9) }, 96},
		{"Frost", auraPalette{rgb{0.2, 0.5, 0.9}, rgb{0.55, 0.88, 1}, rgb{0.95, 1, 1}}, motifFrost,
			func(i int, r *rand.Rand) float64 { return float64(i%2) * 5 }, 60},
		{"Arcane", auraPalette{rgb{0.5, 0.2, 0.9}, rgb{0.8, 0.5, 1}, rgb{1, 0.92, 1}}, motifArcane, zero, 120},
		{"Nature", auraPalette{rgb{0.1, 0.55, 0.12}, rgb{0.4, 0.85, 0.25}, rgb{0.9, 1, 0.7}}, motifNature,
			func(i int, r *rand.Rand) float64 { return 4 * math.Sin(float64(i)*0.55) }, 96},
		{"Holy", auraPalette{rgb{0.9, 0.65, 0.2}, rgb{1, 0.88, 0.5}, rgb{1, 1, 0.95}}, motifHoly, zero, 120},
		{"Shadow", auraPalette{rgb{0.3, 0.1, 0.5}, rgb{0.55, 0.3, 0.8}, rgb{0.85, 0.7, 1}}, motifShadow,
			func(i int, r *rand.Rand) float64 { return 7*math.Sin(float64(i)*0.45) + 3*math.Sin(float64(i)*1.3) }, 96},
		{"Fel", auraPalette{rgb{0.05, 0.5, 0.1}, rgb{0.3, 1, 0.2}, rgb{0.9, 1, 0.65}}, motifFel,
			func(i int, r *rand.Rand) float64 { return (r.Float64() - 0.3) * 10 }, 72},
		{"Blood", auraPalette{rgb{0.55, 0.03, 0.05}, rgb{0.9, 0.15, 0.15}, rgb{1, 0.85, 0.85}}, motifBlood,
			func(i int, r *rand.Rand) float64 { return 2 * math.Sin(float64(i)*0.8) }, 96},
		{"Lunar", auraPalette{rgb{0.35, 0.5, 0.95}, rgb{0.8, 0.85, 1}, rgb{1, 0.97, 0.8}}, motifLunar, zero, 120},
	}
}

// taper2: dick am Anfang, spitz am Ende (Blitz, Strahlen)
func taper2(w float64) func(float64) float64 {
	return func(t float64) float64 { return w * (1 - 0.8*t) }
}

// Blitz: gezackte, verzweigte Bögen von innen nach außen mit weichem Hof
func motifLightning(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	r1 := auraInner + (auraOuter-auraInner)*scale*(0.85+r.Float64()*0.15)
	jag := 0.0
	bolt := line(a, auraInner, r1, 8, func(i int, t float64) float64 {
		if i == 0 {
			return 0
		}
		jag += (r.Float64() - 0.5) * 16
		jag *= 0.75
		return jag
	})
	c.stroke(bolt, constW(11), 11, 0.3, 0)
	c.stroke(bolt, taper2(3.6), 4, 1, 1)
	for b := 0; b < 2; b++ { // Abzweige
		i := 3 + b*2
		dir := sgn(b) * (0.5 + r.Float64()*0.3)
		p := bolt[i]
		pts := []pt{p}
		for s := 1; s <= 3; s++ {
			ang := a + dir + (r.Float64()-0.5)*0.9
			p = pt{p.x + math.Cos(ang)*9*scale, p.y + math.Sin(ang)*9*scale}
			pts = append(pts, p)
		}
		c.stroke(pts, taper2(2.4), 3, 0.9, 1)
	}
	c.dot(bolt[len(bolt)-1], 3.2, 0.8)
}

// Feuer: drei Flammenzungen, die mittlere höher
func motifFire(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	for _, f := range []struct{ da, len, w float64 }{{0, 1, 13}, {-0.17, 0.62, 9}, {0.17, 0.7, 9}} {
		ph := r.Float64() * 6
		r1 := auraInner + (auraOuter-auraInner)*f.len*scale
		pts := line(a+f.da, auraInner+4, r1, 8, func(i int, t float64) float64 {
			return 9 * t * math.Sin(t*3.4+ph)
		})
		flame := func(t float64) float64 { return f.w * math.Sin(math.Pi*math.Pow(t, 0.55)) }
		c.stroke(pts, flame, f.w, 0.8, 0.6)
	}
}

// Frost: Eissplitter, der Hauptsplitter mit Seitenkristallen
func motifFrost(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	kite := func(w float64) func(float64) float64 {
		return func(t float64) float64 {
			if t < 0.3 {
				return w * t / 0.3
			}
			return w * (1 - t) / 0.7
		}
	}
	r1 := auraInner + (auraOuter-auraInner)*scale
	c.stroke(line(a, auraInner, r1, 2, straight), kite(11), 11, 0.9, 0.9)
	for _, s := range []struct{ side, at, ln float64 }{{-1, 0.4, 0.4}, {1, 0.5, 0.35}, {-1, 0.68, 0.22}} {
		base := auraInner + (r1-auraInner)*s.at
		ang := a + s.side*0.62
		p := auraPolar(a, base, 0)
		l := (r1 - auraInner) * s.ln
		c.stroke([]pt{p, {p.x + math.Cos(ang)*l, p.y + math.Sin(ang)*l}}, kite(6), 6, 0.85, 0.9)
	}
	c.dot(auraPolar(a+0.28*sgn(slot), auraInner+8, 0), 2.4, 0.7)
}

// Arkan: Runenkreis mit umlaufenden Glyphen und Bogenstücken
func motifArcane(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	const rad = 100.0
	c.stroke(arc(a-0.22, a+0.22, rad, 12, nil), constW(2.2), 3, 0.8, 0.9)
	c.stroke(arc(a-0.12, a+0.12, rad-12, 8, nil), constW(1.6), 2, 0.6, 0.9)
	g := auraPolar(a, rad, 0)
	var ring []pt
	for i := 0; i <= 18; i++ {
		t := float64(i) * 2 * math.Pi / 18
		ring = append(ring, pt{g.x + math.Cos(t)*10, g.y + math.Sin(t)*10})
	}
	c.stroke(ring, constW(2), 3, 0.8, 0.9)
	// Rune: zwei Striche im Kreis, je nach Platz gedreht
	ang := a + float64(slot)*0.7
	for k := 0; k < 2; k++ {
		d := ang + float64(k)*math.Pi/2*(1+float64(slot%3)*0.3)
		c.stroke([]pt{{g.x - math.Cos(d)*6, g.y - math.Sin(d)*6}, {g.x + math.Cos(d)*6, g.y + math.Sin(d)*6}}, constW(1.5), 2, 0.8, 0.9)
	}
	c.dot(g, 2.2, 0.9)
	c.dot(auraPolar(a, rad+19, 0), 2, 0.8)
}

// Natur: Ranke entlang des Rings mit wechselständigen Blättern
func motifNature(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	const rad = 92.0
	wob := r.Float64() * 6
	vine := arc(a-0.3, a+0.3, rad, 14, func(t float64) float64 { return 6 * math.Sin(t*7+wob) })
	c.stroke(vine, taper(3), 4, 0.8, 0.8)
	leaf := func(t float64) float64 { return 9 * math.Sin(math.Pi*math.Pow(t, 0.75)) }
	for i, at := range []float64{0.2, 0.5, 0.8} {
		base := vine[int(at*14)]
		side := sgn(i + slot)
		dir := a + side*0.9 + (r.Float64()-0.5)*0.3
		var pts []pt
		for s := 0; s <= 5; s++ {
			ang := dir - side*0.12*float64(s)
			l := float64(s) * 5.5 * scale
			pts = append(pts, pt{base.x + math.Cos(ang)*l, base.y + math.Sin(ang)*l})
		}
		c.stroke(pts, leaf, 9, 0.85, 0.6)
	}
	c.dot(vine[len(vine)-1], 2.6, 0.8)
}

// Heilig: Strahlen mit Funkelstern am Ende und weichem Heiligenschein
func motifHoly(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	ray := func(w float64) func(float64) float64 {
		return func(t float64) float64 { return w * math.Pow(1-t, 0.8) }
	}
	r1 := auraInner + (auraOuter+4-auraInner)*scale
	c.stroke(line(a, auraInner, r1, 2, straight), ray(6), 6, 0.85, 1)
	for _, d := range []float64{-0.11, 0.11} {
		c.stroke(line(a+d, auraInner+4, auraInner+(r1-auraInner)*0.6, 2, straight), ray(3.2), 3.2, 0.7, 1)
	}
	c.stroke(arc(a-0.3, a+0.3, auraInner+8, 10, nil), constW(5), 5, 0.22, 0)
	s := auraPolar(a, r1+2, 0)
	for _, d := range []float64{0, math.Pi / 2} {
		dx, dy := math.Cos(a+d)*9, math.Sin(a+d)*9
		c.stroke([]pt{{s.x - dx, s.y - dy}, {s.x + dx, s.y + dy}}, taper(2.2), 3, 0.9, 1)
	}
}

// Schatten: lange, weiche, eingerollte Rauchfahnen ohne harten Kern
func motifShadow(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	for k, f := range []struct{ da, w, in float64 }{{0, 11, 0.55}, {0.2, 6, 0.4}, {-0.18, 5, 0.4}} {
		ph := r.Float64() * 6
		dir := sgn(slot + k)
		pts := line(a+f.da, auraInner, auraInner+(auraOuter-8-auraInner)*scale*(1-0.15*float64(k)), 10, func(i int, t float64) float64 {
			return dir * 24 * math.Sin(t*2.6+ph) * t
		})
		c.stroke(pts, func(t float64) float64 { return f.w * math.Sin(math.Pi*math.Pow(t, 0.7)) }, f.w, f.in, 0.25)
	}
	c.dot(auraPolar(a+0.1, auraOuter-4, 8), 3, 0.35)
}

// Teufel: schmale, zerrissene grüne Flammen mit Zacken und Funken
func motifFel(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	r1 := auraInner + (auraOuter+2-auraInner)*scale
	lean := sgn(slot) * 12
	pts := line(a, auraInner, r1, 9, func(i int, t float64) float64 { return lean*t*t + (r.Float64()-0.5)*4*t })
	saw := func(t float64) float64 {
		return 8 * math.Sin(math.Pi*math.Pow(t, 0.5)) * (0.55 + 0.45*math.Abs(math.Sin(t*17)))
	}
	c.stroke(pts, saw, 8, 0.85, 0.7)
	for k := 0; k < 2; k++ {
		da := (0.2 + 0.1*float64(k)) * sgn(k+slot)
		pts := line(a+da, auraInner+2, auraInner+(r1-auraInner)*0.7, 6, func(i int, t float64) float64 { return (r.Float64() - 0.5) * 7 * t })
		c.stroke(pts, taper2(2.6), 3, 0.8, 0.8)
	}
	c.dot(auraPolar(a+0.12*sgn(slot), r1+7, 0), 2, 0.8)
}

// Blut/Stahl: gebogene Klingenstriche und Bluttropfen
func motifBlood(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	if slot%2 == 0 { // Klingenhieb
		c.stroke(arc(a-0.4, a+0.4, 96, 14, func(t float64) float64 { return 10 * math.Sin(math.Pi*t) }), taper(8), 9, 1, 1)
		c.stroke(arc(a-0.25, a+0.25, 90, 8, func(t float64) float64 { return 7 * math.Sin(math.Pi*t) }), taper(3.5), 4, 0.7, 1)
		for k := 0; k < 3; k++ {
			c.dot(auraPolar(a+(r.Float64()-0.5)*0.5, 114+r.Float64()*8, 0), 2.2, 0.8)
		}
		return
	}
	drop := func(p pt, ang, size float64) { // Tropfen: Spitze zeigt zum Ring
		tip := pt{p.x + math.Cos(ang)*size*1.7, p.y + math.Sin(ang)*size*1.7}
		c.stroke([]pt{tip, p}, func(t float64) float64 { return size * math.Pow(t, 1.2) }, size, 0.9, 0.7)
		c.dot(p, size, 0.9)
	}
	drop(auraPolar(a, 80, 0), a, 11*scale)
	drop(auraPolar(a+0.16, 98, 0), a, 7.5*scale)
	drop(auraPolar(a-0.14, 108, 0), a, 5.5*scale)
	drop(auraPolar(a+0.03, 118, 0), a, 2.11*scale)
}

// Mond/Sonne: Sichel und Sonnenkorona im Wechsel
func motifLunar(c *auraCanvas, r *rand.Rand, slot int, a, scale float64) {
	if slot%2 == 0 {
		cr := auraPolar(a, 98, 0)
		off := auraPolar(a, 98+9, 0)
		const rad = 15.0
		for y := int(cr.y - rad*2.5); y <= int(cr.y+rad*2.5); y++ {
			for x := int(cr.x - rad*2.5); x <= int(cr.x+rad*2.5); x++ {
				if x < 0 || y < 0 || x >= auraSize || y >= auraSize {
					continue
				}
				px, py := float64(x)+0.5, float64(y)+0.5
				d1 := rad - math.Hypot(px-cr.x, py-cr.y)
				d2 := math.Hypot(px-off.x, py-off.y) - (rad - 1)
				s := math.Min(d1, d2)
				glow := 0.35 * math.Exp(-math.Pow(math.Hypot(px-cr.x, py-cr.y)/(rad*1.5), 2))
				c.h[y*auraSize+x] += glow*0.4 + 1.1*smooth01(s/4)
			}
		}
		c.dot(auraPolar(a+0.17, 84, 0), 1.8, 0.8)
		return
	}
	s := auraPolar(a, 100, 0)
	c.dot(s, 6.5, 1.1)
	c.dot(s, 16, 0.2)
	for k := 0; k < 12; k++ {
		ang := float64(k) * math.Pi / 6
		l0, l1 := 9.0, 15.0
		if k%2 == 0 {
			l1 = 22
		}
		c.stroke([]pt{{s.x + math.Cos(ang)*l0, s.y + math.Sin(ang)*l0}, {s.x + math.Cos(ang)*l1, s.y + math.Sin(ang)*l1}}, taper2(2.2), 2.5, 0.8, 1)
	}
}
